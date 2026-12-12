#include "settings_store.h"
#include "AdapterSteamService.h"
#include "FakeAdapter.h"
#include "SteamTypes.h"
#include "app_services.h"
#include "fake_backend.h"
#include "../delayed_image_server.h"
#include "../preview/test_gif_fixture.h"

#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPointer>
#include <QPointingDevice>
#include <QQmlApplicationEngine>
#include <QSet>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSettings>
#include <QTemporaryDir>
#include <QTest>
#include <QWheelEvent>

#include <algorithm>
#include <cstdio>
#include <functional>
#include <memory>

// ============================
// Config
// ============================

namespace {

constexpr char kModuleUri[] = "LwpeGui.App";
constexpr char kRootComponent[] = "Main";
constexpr char kThemeUri[] = "LwpeGui.Theme";
constexpr char kThemeType[] = "Theme";
constexpr char kWorkshopModelType[] = "WorkshopModel";
constexpr int kPumpSliceMs = 10;
constexpr int kStartupPumpMs = 1000;
constexpr int kSettleMs = 900;
constexpr int kWaitTimeoutMs = 8000;
// Real Wayland mouse shape replayed by the wheel scenarios; the seat mislabels it as a touchpad.
constexpr int kAngleDeltaY = 120;
constexpr int kPixelDeltaY = 15;
constexpr int kNotchIntervalMs = 25;
constexpr int kWheelRecordMs = 2000;
// Fastest speed the app allows: the hardest case for smoothness.
constexpr double kDefaultScrollSpeed = kScrollSpeedMax;
constexpr int kDefaultNotches = 5;
constexpr double kDistanceToleranceRatio = 0.05;
constexpr double kMaxFrameStepRatio = 0.40;
constexpr int kMinSmoothFrames = 6;
constexpr double kEpsilonPx = 0.01;

// Enough rows that the first card leaves the GridView cache buffer and its delegate is recycled.
constexpr int kWallpaperCount = 240;
constexpr int kGifFrames = 3;
constexpr int kGifFrameMs = 100;
constexpr int kResumeFrameMs = 1000;
constexpr int kMaxScrollNotches = 400;
constexpr int kAwaySettleMs = 600;
// Extra notches past the card leaving the viewport, so its delegate leaves the
// GridView cache buffer and is recycled for other rows before coming back.
constexpr int kAwayExtraNotches = 3;
constexpr int kCardInsetPx = 6;
constexpr int kPixelTolerance = 24;
constexpr int kOffsetSearchPx = 6;
constexpr int kFrameSaveIntervalMs = 100;

constexpr char kSteamTitle1[] = "Probe Wallpaper One";
constexpr char kSteamTitle2[] = "Probe Wallpaper Two";
constexpr char kSteamTitle3[] = "Probe Wallpaper Three";
constexpr char kSteamAuthor[] = "100000001";
constexpr char kSteamDescription[] = "Probe workshop description one.";
constexpr int kContextMenuSampleMs = 1200;
constexpr int kSidebarFadeSampleMs = 4000;
constexpr int kSidebarRapidClickGapMs = 70;
constexpr int kSidebarRapidClickCount = 3;
constexpr int kSteamTotalResults = 150;
constexpr char kSteamPageOneFirstId[] = "4000000001";
constexpr char kSteamPageTwoFirstId[] = "4000000004";
constexpr char kSteamPageThreeFirstId[] = "4000000007";
constexpr int kSlowSteamDelayMs = 1500;
constexpr int kWorkshopPageSampleMs = 16;
constexpr double kOpacityEps = 0.001;
constexpr double kEnterStaggerEps = 0.01;
constexpr int kShimmerReplyMs = 2000;
constexpr int kShimmerSampleMs = 50;
constexpr int kShimmerBandMinMovePx = 10;
constexpr double kFirstFrameOpacityMax = 0.05;
constexpr int kMinWaitingSpinnerFrames = 3;
constexpr int kResumeCardIndex = 0;
constexpr double kReentryFirstFrameMaxOpacity = 0.1;
constexpr double kReentryFlashHighOpacity = 0.5;
constexpr double kReentryFlashLowOpacity = 0.2;
constexpr double kReentrySettledOpacity = 0.9;
constexpr int kViewSwitchSampleMs = 16;
constexpr int kHoverLeaveSampleMs = 300;
constexpr int kHoverSettleMs = 500;
constexpr double kHoverLuminanceSlack = 0.01;

} // namespace

// ============================
// Helpers
// ============================

namespace {

lwpe_gui::steam::SteamItem steamItem(quint64 id, const char *title, const char *description, const QStringList &tags,
                                     quint64 owner, const QString &previewUrl) {
    lwpe_gui::steam::SteamItem item;
    item.publishedFileId = id;
    item.title = QString::fromLatin1(title);
    item.description = QString::fromLatin1(description);
    item.previewUrl = previewUrl;
    item.ownerSteamId = owner;
    item.tags = tags;
    item.timeCreated = 1700000000;
    item.timeUpdated = 1700100000;
    item.numSubscriptions = 1200;
    item.numFavorites = 30;
    item.numUniqueWebsiteViews = 5000;
    item.fileSize = 2048;
    item.numUpvotes = 42;
    return item;
}

std::unique_ptr<lwpe_gui::steam::SteamService> makeSteam(const QString &previewUrl, int queryDelayMs) {
    auto adapter = std::make_unique<lwpe_gui::steam::FakeAdapter>(
        QByteArray(R"({"subscriptions":[{"fileId":"4000000001","state":1}]})"));
    adapter->setQueryDelayMs(queryDelayMs);
    adapter->setQueryHandler([previewUrl](const lwpe_gui::steam::SteamQuery &query) {
        lwpe_gui::steam::SteamPage page;
        page.totalResults = kSteamTotalResults;
        const quint64 base = 4000000001ULL + static_cast<quint64>(qMax(0, query.page - 1)) * 3;
        const QString suffix = query.page > 1 ? QStringLiteral(" Page %1").arg(query.page) : QString();
        const QString title1 = QString::fromLatin1(kSteamTitle1) + suffix;
        const QString title2 = QString::fromLatin1(kSteamTitle2) + suffix;
        const QString title3 = QString::fromLatin1(kSteamTitle3) + suffix;
        page.items = {
            steamItem(base, title1.toLatin1().constData(), kSteamDescription,
                      {QStringLiteral("Nature"), QStringLiteral("Scenery")}, 100000001ULL, previewUrl),
            steamItem(base + 1, title2.toLatin1().constData(), "Probe workshop description two.",
                      {QStringLiteral("Anime")}, 100000002ULL, previewUrl),
            steamItem(base + 2, title3.toLatin1().constData(), "Probe workshop description three.",
                      {QStringLiteral("Abstract")}, 100000003ULL, previewUrl),
        };
        return lwpe_gui::steam::okResult(page);
    });
    return std::make_unique<lwpe_gui::steam::AdapterSteamService>(std::move(adapter));
}

QString previewGifFileName(int gifFrameMs) {
    return gifFrameMs >= kResumeFrameMs ? QStringLiteral("preview-slow.gif") : QStringLiteral("preview.gif");
}

// One GIF file per wallpaper (same pixels, different path) so delegate
// recycling rebinds the source like it does for real wallpapers.
QStringList sharedPreviewPaths(const QString &fixtureDir, int gifFrameMs) {
    const QString preview =
        QStringLiteral("wallpaper://") + fixtureDir + QLatin1Char('/') + previewGifFileName(gifFrameMs);
    return QStringList(kWallpaperCount, preview);
}

QJsonObject probeWallpapers(const QStringList &previewPaths) {
    QJsonObject wallpapers;
    for (int i = 0; i < kWallpaperCount; ++i) {
        const QString title = QStringLiteral("Title %1").arg(i, 3, 10, QLatin1Char('0'));
        QJsonObject entry{
            {QStringLiteral("previewPath"), previewPaths.at(i)},
            {QStringLiteral("folderPath"), QStringLiteral("/probe/%1").arg(i)},
            {QStringLiteral("installDate"), 1700000000 + i},
            {QStringLiteral("projectData"),
             QJsonObject{
                 {QStringLiteral("title"), title},
                 {QStringLiteral("type"), QStringLiteral("Scene")},
                 {QStringLiteral("tags"), QJsonArray{QStringLiteral("Nature")}},
                 {QStringLiteral("contentrating"), QStringLiteral("everyone")},
                 {QStringLiteral("approved"), false},
                 {QStringLiteral("workshopid"), QString()},
             }},
        };
        wallpapers.insert(QStringLiteral("id%1").arg(i), entry);
    }
    return wallpapers;
}

bool isTextItem(const QQuickItem *item) {
    for (const QMetaObject *meta = item->metaObject(); meta != nullptr; meta = meta->superClass()) {
        if (QLatin1StringView(meta->className()) == QLatin1StringView("QQuickText")) {
            return true;
        }
    }
    return false;
}

bool effectivelyVisible(const QQuickItem *item) {
    for (const QQuickItem *current = item; current != nullptr; current = current->parentItem()) {
        if (!current->isVisible() || current->opacity() <= 0.0) {
            return false;
        }
    }
    return true;
}

double effectiveOpacity(const QQuickItem *item) {
    double opacity = 1.0;
    for (const QQuickItem *current = item; current != nullptr; current = current->parentItem()) {
        opacity *= current->opacity();
    }
    return opacity;
}

bool chainVisible(const QQuickItem *item) {
    for (const QQuickItem *current = item; current != nullptr; current = current->parentItem()) {
        if (!current->isVisible()) {
            return false;
        }
    }
    return true;
}

// Card times its delegate wrapper only: ancestors above the view (results, tab slot) run their own fades.
double cardLocalOpacity(const QQuickItem *card, const QQuickItem *contentItem) {
    double opacity = 1.0;
    for (const QQuickItem *current = card; current != nullptr && current != contentItem;
         current = current->parentItem()) {
        opacity *= current->opacity();
    }
    return opacity;
}

double cardLocalScale(const QQuickItem *card, const QQuickItem *contentItem) {
    double scale = 1.0;
    for (const QQuickItem *current = card; current != nullptr && current != contentItem;
         current = current->parentItem()) {
        scale *= current->scale();
    }
    return scale;
}

void collectItems(QQuickItem *item, const std::function<bool(QQuickItem *)> &predicate, QList<QQuickItem *> &out) {
    if (predicate(item)) {
        out.append(item);
    }
    for (QQuickItem *child : item->childItems()) {
        collectItems(child, predicate, out);
    }
}

bool transitionSpinnerVisible(QQuickItem *root) {
    QList<QQuickItem *> found;
    collectItems(
        root,
        [](QQuickItem *item) {
            return item->property("objectName").toString() == QLatin1StringView("transitionSpinner")
                   && item->isVisible();
        },
        found);
    for (QQuickItem *spinner : found) {
        if (effectiveOpacity(spinner) > 0.0) {
            return true;
        }
    }
    return false;
}

bool isCard(QQuickItem *item) {
    return item->property("folderId").isValid() && item->metaObject()->indexOfProperty("folderId") >= 0
           && (item->property("imageReady").isValid() || item->metaObject()->indexOfProperty("isWorkshop") >= 0);
}

QList<QQuickItem *> cardsIn(QQuickItem *root) {
    QList<QQuickItem *> cards;
    // Pooled GridView delegates are parked outside the content item with a stale
    // folderId and a scene position at the origin; only live delegates count.
    QQuickItem *content = qvariant_cast<QQuickItem *>(root->property("contentItem"));
    collectItems(content != nullptr ? content : root, isCard, cards);
    return cards;
}

QQuickItem *findCardGrid(QQuickItem *root) {
    QList<QQuickItem *> grids;
    collectItems(
        root,
        [](QQuickItem *item) {
            return QString::fromLatin1(item->metaObject()->className()).startsWith(QLatin1StringView("QQuickGridView"))
                   && effectivelyVisible(item) && item->width() > 0;
        },
        grids);
    QQuickItem *best = nullptr;
    int bestCount = -1;
    for (QQuickItem *grid : grids) {
        const int count = cardsIn(grid).size();
        if (count > bestCount) {
            best = grid;
            bestCount = count;
        }
    }
    return best;
}

bool anySpinnerVisible(QQuickItem *root) {
    QList<QQuickItem *> found;
    collectItems(
        root,
        [](QQuickItem *item) {
            return item->property("spinnerSize").isValid() && effectivelyVisible(item) && item->width() > 0;
        },
        found);
    return !found.isEmpty();
}

QQuickItem *findWorkshopView(QQuickItem *root, bool listMode) {
    QList<QQuickItem *> views;
    const QLatin1String wanted = listMode ? QLatin1StringView("QQuickListView") : QLatin1StringView("QQuickGridView");
    collectItems(
        root,
        [wanted](QQuickItem *item) {
            return QString::fromLatin1(item->metaObject()->className()).startsWith(wanted) && chainVisible(item)
                   && item->width() > 0;
        },
        views);
    QQuickItem *best = nullptr;
    int bestCount = -1;
    for (QQuickItem *view : views) {
        int count = 0;
        for (QQuickItem *card : cardsIn(view)) {
            if (card->property("isWorkshop").toBool()) {
                ++count;
            }
        }
        if (count > bestCount) {
            best = view;
            bestCount = count;
        }
    }
    return best;
}

bool cardIntersectsGrid(QQuickItem *card, QQuickItem *grid) {
    const QRectF rect = card->mapRectToItem(grid, card->boundingRect()).normalized();
    return QRectF(QPointF(0, 0), grid->size()).intersects(rect);
}

bool cardFullyInsideGrid(QQuickItem *card, QQuickItem *grid) {
    const QRectF rect = card->mapRectToItem(grid, card->boundingRect()).normalized();
    return QRectF(QPointF(0, 0), grid->size()).contains(rect);
}

QList<QQuickItem *> visibleCards(QQuickItem *grid) {
    QList<QQuickItem *> visible;
    for (QQuickItem *card : cardsIn(grid)) {
        if (effectivelyVisible(card) && cardIntersectsGrid(card, grid)) {
            visible.append(card);
        }
    }
    std::sort(visible.begin(), visible.end(), [](QQuickItem *a, QQuickItem *b) {
        const QPointF pa = a->mapToScene(QPointF(0, 0));
        const QPointF pb = b->mapToScene(QPointF(0, 0));
        if (qAbs(pa.y() - pb.y()) > 1.0) {
            return pa.y() < pb.y();
        }
        return pa.x() < pb.x();
    });
    return visible;
}

QQuickItem *findByObjectName(QQuickItem *rootItem, const char *objectName) {
    QList<QQuickItem *> found;
    collectItems(
        rootItem,
        [objectName](QQuickItem *item) {
            return item->property("objectName").toString() == QLatin1StringView(objectName);
        },
        found);
    return found.isEmpty() ? nullptr : found.constFirst();
}

QQuickItem *findPreview(QQuickItem *card) {
    QList<QQuickItem *> found;
    collectItems(
        card,
        [](QQuickItem *item) { return item->property("useGif").isValid() && item->property("currentFrame").isValid(); },
        found);
    return found.isEmpty() ? nullptr : found.constFirst();
}

double meanAbsDiff(const QImage &a, const QImage &b, int dx, int dy) {
    const QRect overlap = a.rect().intersected(b.rect().translated(-dx, -dy));
    if (overlap.isEmpty()) {
        return 1e9;
    }
    long long total = 0;
    long long count = 0;
    for (int y = overlap.top(); y <= overlap.bottom(); ++y) {
        for (int x = overlap.left(); x <= overlap.right(); ++x) {
            const QRgb pa = a.pixel(x, y);
            const QRgb pb = b.pixel(x + dx, y + dy);
            total += qAbs(qRed(pa) - qRed(pb)) + qAbs(qGreen(pa) - qGreen(pb)) + qAbs(qBlue(pa) - qBlue(pb));
            ++count;
        }
    }
    return count > 0 ? static_cast<double>(total) / static_cast<double>(count * 3) : 1e9;
}

} // namespace

// ============================
// Main logic
// ============================

class Probe {
  public:
    Probe(QString scenario, QString outDir, QString fixtureDir, double scrollSpeed, int notches, int gifFrameMs,
          int steamDelayMs)
        : m_scenario(std::move(scenario)),
          m_outDir(std::move(outDir)),
          m_fixtureDir(std::move(fixtureDir)),
          m_scrollSpeed(scrollSpeed),
          m_notches(notches),
          m_gifFrameMs(gifFrameMs),
          m_steamDelayMs(steamDelayMs),
          m_wallpaperPayload(probeWallpapers(sharedPreviewPaths(m_fixtureDir, gifFrameMs))) {}

    bool start() {
        if (m_gifDir.isValid()) {
            QStringList previewPaths;
            const QString source = m_fixtureDir + QLatin1Char('/') + previewGifFileName(m_gifFrameMs);
            for (int i = 0; i < kWallpaperCount; ++i) {
                const QString copy = m_gifDir.filePath(QStringLiteral("preview-%1.gif").arg(i));
                QFile::copy(source, copy);
                previewPaths.append(QStringLiteral("wallpaper://") + copy);
            }
            m_wallpaperPayload = probeWallpapers(previewPaths);
        }
        if (m_settingsDir.isValid()) {
            QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, m_settingsDir.path());
        }
        QDir().mkpath(m_outDir);
        if (!m_backend.listen()) {
            std::printf("probe %s: ERROR backend listen failed\n", qPrintable(m_scenario));
            return false;
        }
        QString previewUrl = QUrl::fromLocalFile(m_fixtureDir + QStringLiteral("/preview.png")).toString();
        if (m_scenario == QLatin1StringView("shimmer")) {
            if (!m_shimmerServer.listen()) {
                std::printf("probe %s: ERROR shimmer server listen failed\n", qPrintable(m_scenario));
                return false;
            }
            previewUrl = m_shimmerServer.baseUrl() + QStringLiteral("shimmer-preview.png");
        }
        if (m_scenario == QLatin1StringView("workshopgif")) {
            const QString gifPath = QDir(m_outDir).filePath(QStringLiteral("animated.gif"));
            preview_test::writeAnimatedGif(gifPath);
            previewUrl = QUrl::fromLocalFile(gifPath).toString();
        }
        m_services = std::make_unique<AppServices>(m_backend.socketPath(), makeSteam(previewUrl, m_steamDelayMs));
        if (!m_backend.acceptPeer()) {
            std::printf("probe %s: ERROR backend peer failed\n", qPrintable(m_scenario));
            return false;
        }
        m_engine = std::make_unique<QQmlApplicationEngine>();
        m_services->registerSingletons(m_engine.get());
        m_engine->loadFromModule(QString::fromLatin1(kModuleUri), QString::fromLatin1(kRootComponent));
        if (m_engine->rootObjects().isEmpty()) {
            std::printf("probe %s: ERROR root load failed\n", qPrintable(m_scenario));
            return false;
        }
        m_window = qobject_cast<QQuickWindow *>(m_engine->rootObjects().constFirst());
        if (m_window == nullptr) {
            std::printf("probe %s: ERROR root is not a window\n", qPrintable(m_scenario));
            return false;
        }
        m_wheelDevice = std::make_unique<QPointingDevice>(
            QStringLiteral("probe-wheel"), 1, QInputDevice::DeviceType::TouchPad, QPointingDevice::PointerType::Generic,
            QInputDevice::Capability::Position, 1, 0);
        QObject::connect(m_window, &QQuickWindow::frameSwapped, [this] { onFrameSwapped(); });
        pumpBackend(kStartupPumpMs);
        return true;
    }

    int run() {
        m_clock.start();
        if (!start()) {
            return 2;
        }
        int result = 2;
        if (m_scenario == QLatin1StringView("wheel")) {
            result = runWheel();
        } else if (m_scenario == QLatin1StringView("resume")) {
            result = runResume();
        } else if (m_scenario == QLatin1StringView("workshopgif")) {
            result = runWorkshopGif();
        } else if (m_scenario == QLatin1StringView("workshop")) {
            result = runWorkshop();
        } else if (m_scenario == QLatin1StringView("workshoppage")
                   || m_scenario == QLatin1StringView("workshoppage-slow")) {
            result = runWorkshopPage();
        } else if (m_scenario == QLatin1StringView("workshopfirst")) {
            result = runWorkshopFirst();
        } else if (m_scenario == QLatin1StringView("contextmenu")) {
            result = runContextMenu();
        } else if (m_scenario == QLatin1StringView("shimmer")) {
            result = runShimmer();
        } else if (m_scenario == QLatin1StringView("sidebar-fade")) {
            result = runSidebarFade();
        } else if (m_scenario == QLatin1StringView("viewswitch")) {
            result = runViewSwitch();
        } else if (m_scenario == QLatin1StringView("hoverflash")) {
            result = runHoverFlash();
        }
        return result;
    }

  private:
    void pumpBackend(int ms) {
        QElapsedTimer timer;
        timer.start();
        while (timer.elapsed() < ms) {
            if (m_backend.hasRequest(kPumpSliceMs)) {
                const QJsonObject request = m_backend.nextRequest();
                m_backend.replyResult(request, resultFor(request.value(QStringLiteral("method")).toString()));
            }
            if (m_frameDirty) {
                m_frameDirty = false;
                serviceFrameGrabs();
            }
        }
    }

    // Grabs run here, not in frameSwapped: grabWindow inside the swap signal deadlocks the render loop.
    void serviceFrameGrabs() {
        if (m_grabbing) {
            return;
        }
        if (m_workshopFrameRecording) {
            recordWorkshopFrame();
        }
        if ((m_wheelRecording || m_menuRecording)
            && m_recordTimer.elapsed() - m_lastFrameSaveMs >= kFrameSaveIntervalMs) {
            m_lastFrameSaveMs = m_recordTimer.elapsed();
            saveGrab(QStringLiteral("frame_%1.png").arg(m_frameSaveCount++, 4, 10, QLatin1Char('0')));
        }
        if (m_resumeRecording) {
            if (m_resumePhase == QLatin1StringView("returning")) {
                recordReentrySample();
            }
            recordResumeGrab();
        }
    }

    bool waitFor(const std::function<bool()> &predicate, int timeoutMs) {
        QElapsedTimer timer;
        timer.start();
        while (timer.elapsed() < timeoutMs) {
            if (predicate()) {
                return true;
            }
            pumpBackend(kPumpSliceMs);
        }
        return predicate();
    }

    QJsonValue resultFor(const QString &method) {
        if (method == QLatin1StringView("get-config")) {
            return QJsonObject{{QStringLiteral("scrollSpeed"), m_scrollSpeed},
                               {QStringLiteral("performanceMode"), false},
                               {QStringLiteral("uiTransparency"), 90},
                               {QStringLiteral("volume"), 100}};
        }
        if (method == QLatin1StringView("load-wallpapers")) {
            return QJsonObject{{QStringLiteral("wallpapers"), m_wallpaperPayload},
                               {QStringLiteral("workshopPathValid"), true},
                               {QStringLiteral("wallpaperEnginePathValid"), true}};
        }
        if (method == QLatin1StringView("get-startup-problems")) {
            return QJsonArray{};
        }
        if (method == QLatin1StringView("get-wallpaper-base-path")
            || method == QLatin1StringView("get-assets-base-path")) {
            return m_fixtureDir;
        }
        if (method == QLatin1StringView("get-screens")) {
            return QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("screens"), QJsonArray{}}};
        }
        if (method == QLatin1StringView("get-installed-filters")
            || method == QLatin1StringView("get-workshop-filters")) {
            return QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("filters"), QJsonObject{}}};
        }
        if (method == QLatin1StringView("get-playlists")) {
            return QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("playlists"), QJsonArray{}}};
        }
        if (method == QLatin1StringView("get-playlist-status")) {
            return QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("status"), QJsonObject{}}};
        }
        if (method == QLatin1StringView("is-preview-running")) {
            return QJsonObject{{QStringLiteral("running"), false}};
        }
        if (method == QLatin1StringView("get-wallpaper-size")) {
            return QJsonObject{{QStringLiteral("size"), 1024}};
        }
        return QJsonObject{{QStringLiteral("success"), true}};
    }

    bool waitForHome() {
        QObject *wallpapers =
            m_engine->singletonInstance<QObject *>(QString::fromLatin1(kModuleUri), QStringLiteral("Wallpapers"));
        const bool loaded = waitFor(
            [this, wallpapers] {
                return wallpapers != nullptr && wallpapers->property("count").toInt() == kWallpaperCount
                       && findCardGrid(m_window->contentItem()) != nullptr
                       && !visibleCards(findCardGrid(m_window->contentItem())).isEmpty();
            },
            kWaitTimeoutMs);
        if (!loaded) {
            bool present = false;
            const double opacity = maxCardEffectiveOpacity(findHomeView(false), present);
            QQuickItem *homeGrid = findHomeView(false);
            QQuickItem *flyLayer = homeGrid != nullptr ? homeGrid->parentItem() : nullptr;
            QString viewPhase;
            for (QQuickItem *current = homeGrid; current != nullptr; current = current->parentItem()) {
                if (current->property("_viewPhase").isValid()) {
                    viewPhase = current->property("_viewPhase").toString();
                    break;
                }
            }
            std::printf("probe %s: home-not-ready count=%d grid=%p present=%d maxCardOpacity=%.3f flyOpacity=%.3f "
                        "viewPhase=%s\n",
                        qPrintable(m_scenario), wallpapers != nullptr ? wallpapers->property("count").toInt() : -1,
                        static_cast<void *>(findCardGrid(m_window->contentItem())), present ? 1 : 0, opacity,
                        flyLayer != nullptr ? flyLayer->opacity() : -1.0, qPrintable(viewPhase));
            return false;
        }
        QObject *theme =
            m_engine->singletonInstance<QObject *>(QString::fromLatin1(kThemeUri), QString::fromLatin1(kThemeType));
        if (theme != nullptr) {
            waitFor([theme, this] { return qAbs(theme->property("scrollSpeed").toDouble() - m_scrollSpeed) < 0.01; },
                    kWaitTimeoutMs);
        }
        pumpBackend(kSettleMs);
        m_grid = findCardGrid(m_window->contentItem());
        return m_grid != nullptr;
    }

    void sendWheel(const QPointF &windowPos, int angleDeltaY, int pixelDeltaY) {
        const QPoint global = m_window->mapToGlobal(windowPos.toPoint());
        QWheelEvent event(windowPos, QPointF(global), QPoint(0, pixelDeltaY), QPoint(0, angleDeltaY), Qt::NoButton,
                          Qt::NoModifier, Qt::NoScrollPhase, false, Qt::MouseEventNotSynthesized, m_wheelDevice.get());
        QGuiApplication::sendEvent(m_window, &event);
    }

    QPointF gridCentre() const { return m_grid->mapToScene(QPointF(m_grid->width() / 2.0, m_grid->height() / 2.0)); }

    double gridContentY() const { return m_grid->property("contentY").toDouble(); }

    bool saveGrab(const QString &name) {
        if (m_grabbing) {
            return false;
        }
        m_grabbing = true;
        const bool saved = m_window->grabWindow().save(QDir(m_outDir).filePath(name));
        m_grabbing = false;
        return saved;
    }

    QImage grabCardCrop(QQuickItem *card) {
        if (m_grabbing || card == nullptr) {
            return {};
        }
        const QRectF sceneRect = card->mapRectToScene(card->boundingRect())
                                     .adjusted(kCardInsetPx, kCardInsetPx, -kCardInsetPx, -kCardInsetPx);
        m_grabbing = true;
        const QImage frame = m_window->grabWindow();
        m_grabbing = false;
        const QRect rect = sceneRect.toRect().intersected(frame.rect());
        return rect.isValid() && !rect.isEmpty() ? frame.copy(rect) : QImage();
    }

    void onFrameSwapped() {
        if (m_wheelRecording && m_grid != nullptr) {
            QJsonObject entry{{QStringLiteral("t_ms"), static_cast<double>(m_recordTimer.elapsed())},
                              {QStringLiteral("contentY"), gridContentY()}};
            m_timeline.append(entry);
        }
        if (m_menuRecording) {
            QJsonObject entry{{QStringLiteral("t_ms"), static_cast<double>(m_recordTimer.elapsed())}};
            if (m_contextMenu != nullptr) {
                entry.insert(QStringLiteral("opened"), m_contextMenu->property("opened").toBool());
                entry.insert(QStringLiteral("opacity"), m_contextMenu->property("opacity").toDouble());
                entry.insert(QStringLiteral("scale"), m_contextMenu->property("scale").toDouble());
                entry.insert(QStringLiteral("visible"), m_contextMenu->property("visible").toBool());
            }
            m_timeline.append(entry);
        }
        if (m_resumeRecording) {
            m_timeline.append(QJsonObject{{QStringLiteral("t_ms"), static_cast<double>(m_recordTimer.elapsed())},
                                          {QStringLiteral("phase"), m_resumePhase},
                                          {QStringLiteral("contentY"), gridContentY()}});
        }
        if (m_sidebarRecording) {
            QJsonObject entry{{QStringLiteral("t_ms"), static_cast<double>(m_recordTimer.elapsed())},
                              {QStringLiteral("title"), sidebarTitleText()}};
            if (m_sidebarSwap != nullptr) {
                entry.insert(QStringLiteral("opacity"), m_sidebarSwap->opacity());
            }
            if (m_sidebarShell != nullptr) {
                entry.insert(QStringLiteral("phase"), m_sidebarShell->property("swapPhase").toString());
                entry.insert(QStringLiteral("displayed"), m_sidebarShell->property("displayedContentKey").toString());
                entry.insert(QStringLiteral("width"), m_sidebarShell->width());
            }
            m_timeline.append(entry);
        }
        if (m_wheelRecording || m_menuRecording || m_resumeRecording || m_workshopFrameRecording) {
            m_frameDirty = true;
        }
    }

    void writeReport(const QJsonObject &report) {
        const QString path = QDir(m_outDir).filePath(QStringLiteral("timeline.json"));
        QFile file(path);
        if (file.open(QIODevice::WriteOnly)) {
            file.write(QJsonDocument(report).toJson(QJsonDocument::Indented));
        }
    }

    int finish(const QString &scenario, bool pass, const QString &numbers, const QJsonObject &report) {
        std::printf("%s: %s %s wallMs=%lld\n", qPrintable(scenario), pass ? "PASS" : "FAIL", qPrintable(numbers),
                    static_cast<long long>(m_clock.elapsed()));
        std::fflush(stdout);
        writeReport(report);
        return pass ? 0 : 1;
    }

    int runWheel() {
        if (!waitForHome()) {
            return finish("wheel", false, QStringLiteral("setup=grid-not-ready"), {});
        }
        const double startY = gridContentY();
        const double originY = m_grid->property("originY").toDouble();
        const double topMargin = m_grid->property("topMargin").toDouble();
        const double bottomMargin = m_grid->property("bottomMargin").toDouble();
        const double contentHeight = m_grid->property("contentHeight").toDouble();
        const double height = m_grid->property("height").toDouble();
        const double minY = originY - topMargin;
        const double maxY = qMax(minY, originY + contentHeight + bottomMargin - height);
        const double expectedTravel =
            qMin(static_cast<double>(m_notches) * kAngleDeltaY * m_scrollSpeed, maxY - startY);

        m_timeline = QJsonArray{};
        m_wheelRecording = true;
        m_frameSaveCount = 0;
        m_lastFrameSaveMs = -kFrameSaveIntervalMs;
        m_recordTimer.start();
        const QPointF centre = gridCentre();
        for (int i = 0; i < m_notches; ++i) {
            sendWheel(centre, -kAngleDeltaY, -kPixelDeltaY);
            pumpBackend(kNotchIntervalMs);
        }
        while (m_recordTimer.elapsed() < kWheelRecordMs) {
            pumpBackend(20);
        }
        m_wheelRecording = false;
        const double finalY = gridContentY();
        saveGrab(QStringLiteral("frame_final.png"));

        QJsonArray samples = m_timeline;
        samples.append(QJsonObject{{QStringLiteral("t_ms"), static_cast<double>(m_recordTimer.elapsed())},
                                   {QStringLiteral("contentY"), finalY}});
        const double total = finalY - startY;
        int movingFrames = 0;
        double maxStep = 0;
        bool monotonic = true;
        double previous = startY;
        for (const QJsonValue &value : samples) {
            const double y = value.toObject().value(QStringLiteral("contentY")).toDouble();
            const double delta = y - previous;
            if (qAbs(delta) > kEpsilonPx) {
                ++movingFrames;
                maxStep = qMax(maxStep, qAbs(delta));
            }
            if (total >= 0 && delta < -kEpsilonPx) {
                monotonic = false;
            }
            if (total < 0 && delta > kEpsilonPx) {
                monotonic = false;
            }
            previous = y;
        }
        const double maxStepRatio = qAbs(total) > kEpsilonPx ? maxStep / qAbs(total) : 0.0;
        const bool distanceOk = expectedTravel > kEpsilonPx
                                && qAbs(qAbs(total) - expectedTravel) <= kDistanceToleranceRatio * expectedTravel;
        const bool smoothOk = movingFrames >= kMinSmoothFrames && maxStepRatio <= kMaxFrameStepRatio;
        const bool pass = distanceOk && smoothOk && monotonic;

        const QString numbers =
            QStringLiteral("scrollSpeed=%1 notches=%2 angleDeltaY=%3 pixelDeltaY=%4 startY=%5 finalY=%6 total=%7 "
                           "expected=%8 maxY=%9 frames=%10 movingFrames=%11 maxStep=%12 maxStepRatio=%13 monotonic=%14 "
                           "distanceOk=%15 smoothOk=%16")
                .arg(m_scrollSpeed)
                .arg(m_notches)
                .arg(-kAngleDeltaY)
                .arg(-kPixelDeltaY)
                .arg(startY, 0, 'f', 1)
                .arg(finalY, 0, 'f', 1)
                .arg(total, 0, 'f', 1)
                .arg(expectedTravel, 0, 'f', 1)
                .arg(maxY, 0, 'f', 1)
                .arg(samples.size())
                .arg(movingFrames)
                .arg(maxStep, 0, 'f', 1)
                .arg(maxStepRatio, 0, 'f', 3)
                .arg(monotonic)
                .arg(distanceOk)
                .arg(smoothOk);
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("wheel"));
        report.insert(QStringLiteral("scrollSpeed"), m_scrollSpeed);
        report.insert(QStringLiteral("notches"), m_notches);
        report.insert(QStringLiteral("angleDeltaY"), -kAngleDeltaY);
        report.insert(QStringLiteral("pixelDeltaY"), -kPixelDeltaY);
        report.insert(QStringLiteral("startY"), startY);
        report.insert(QStringLiteral("finalY"), finalY);
        report.insert(QStringLiteral("total"), total);
        report.insert(QStringLiteral("expected"), expectedTravel);
        report.insert(QStringLiteral("maxY"), maxY);
        report.insert(QStringLiteral("movingFrames"), movingFrames);
        report.insert(QStringLiteral("maxStep"), maxStep);
        report.insert(QStringLiteral("maxStepRatio"), maxStepRatio);
        report.insert(QStringLiteral("monotonic"), monotonic);
        report.insert(QStringLiteral("distanceOk"), distanceOk);
        report.insert(QStringLiteral("smoothOk"), smoothOk);
        report.insert(QStringLiteral("pass"), pass);
        report.insert(QStringLiteral("samples"), samples);
        return finish("wheel", pass, numbers, report);
    }

    QQuickItem *findCardByFolder(const QString &folderId) {
        if (m_grid == nullptr) {
            return nullptr;
        }
        for (QQuickItem *card : cardsIn(m_grid)) {
            if (card->property("folderId").toString() == folderId) {
                return card;
            }
        }
        return nullptr;
    }

    // Per-frame re-entry sample, serviced from the pump loop like recordResumeGrab.
    void recordReentrySample() {
        if (m_grabbing) {
            return;
        }
        QQuickItem *card = findCardByFolder(m_resumeFolderId);
        if (card == nullptr) {
            return;
        }
        QQuickItem *preview = findByObjectName(card, "previewImage");
        QQuickItem *skeleton = findByObjectName(card, "cardSkeleton");
        const bool intersects = cardIntersectsGrid(card, m_grid);
        const double opacity = preview != nullptr ? effectiveOpacity(preview) : 0.0;
        if (intersects && !m_reentryStarted) {
            m_reentryStarted = true;
            m_reentryFirstOpacity = opacity;
        }
        double pixelLum = -1.0;
        double bgLum = -1.0;
        int pixelMax = -1;
        if (intersects && preview != nullptr) {
            const QPoint cardPoint =
                preview->mapToScene(QPointF(preview->width() / 2.0, preview->height() / 2.0)).toPoint();
            const QPoint bgPoint = card->mapToScene(QPointF(card->width() + 3, card->height() / 2.0)).toPoint();
            m_grabbing = true;
            const QImage frame = m_window->grabWindow();
            m_grabbing = false;
            if (frame.rect().contains(cardPoint)) {
                const QColor color = frame.pixelColor(cardPoint);
                pixelLum = (0.2126 * color.red() + 0.7152 * color.green() + 0.0722 * color.blue()) / 255.0;
                pixelMax = qMax(qMax(color.red(), color.green()), color.blue());
            }
            if (frame.rect().contains(bgPoint)) {
                const QColor color = frame.pixelColor(bgPoint);
                bgLum = (0.2126 * color.red() + 0.7152 * color.green() + 0.0722 * color.blue()) / 255.0;
            }
        }
        m_reentrySamples.append(
            QJsonObject{{QStringLiteral("t_ms"), static_cast<double>(m_recordTimer.elapsed())},
                        {QStringLiteral("contentY"), gridContentY()},
                        {QStringLiteral("intersects"), intersects},
                        {QStringLiteral("opacity"), opacity},
                        {QStringLiteral("previewOpacity"), preview != nullptr ? preview->opacity() : -1.0},
                        {QStringLiteral("revealed"), card->property("revealed").toBool()},
                        {QStringLiteral("showSkeleton"), card->property("showSkeleton").toBool()},
                        {QStringLiteral("skeletonOpacity"), skeleton != nullptr ? skeleton->opacity() : -1.0},
                        {QStringLiteral("pixelLum"), pixelLum},
                        {QStringLiteral("pixelMax"), pixelMax},
                        {QStringLiteral("bgLum"), bgLum},
                        {QStringLiteral("cardGridY"), card->mapToItem(m_grid, QPointF(0, 0)).y()}});
    }

    // Runs from the pump loop, throttled: walking the item tree inside frameSwapped crashes delegate incubation.
    void recordResumeGrab() {
        if (m_recordTimer.elapsed() - m_lastResumeGrabMs < kFrameSaveIntervalMs) {
            return;
        }
        m_lastResumeGrabMs = m_recordTimer.elapsed();
        QQuickItem *card = findCardByFolder(m_resumeFolderId);
        QQuickItem *preview = card != nullptr ? findPreview(card) : nullptr;
        const bool visibleNow = card != nullptr && effectivelyVisible(card) && cardIntersectsGrid(card, m_grid);
        if (!visibleNow || card == nullptr) {
            const int frame = preview != nullptr ? preview->property("currentFrame").toInt() : -1;
            const bool playing = preview != nullptr && preview->property("playing").toBool();
            m_timeline.append(QJsonObject{
                {QStringLiteral("t_ms"), static_cast<double>(m_recordTimer.elapsed())},
                {QStringLiteral("phase"), m_resumePhase},
                {QStringLiteral("contentY"), gridContentY()},
                {QStringLiteral("visible"), visibleNow},
                {QStringLiteral("playing"), playing},
                {QStringLiteral("frame"), frame},
                {QStringLiteral("cardGridY"), card != nullptr ? card->mapToItem(m_grid, QPointF(0, 0)).y() : -1},
                {QStringLiteral("cardVisible"), card != nullptr && card->isVisible()},
                {QStringLiteral("gridHeight"), m_grid != nullptr ? m_grid->height() : -1},
                {QStringLiteral("cacheBuffer"), m_grid != nullptr ? m_grid->property("cacheBuffer").toInt() : -1}});
            return;
        }
        const QImage crop = grabCardCrop(card);
        if (crop.isNull()) {
            return;
        }
        // Read the frame after the grab, so the recorded frame matches the pixels captured.
        preview = findPreview(card);
        const int frame = preview != nullptr ? preview->property("currentFrame").toInt() : -1;
        const bool playing = preview != nullptr && preview->property("playing").toBool();
        m_timeline.append(QJsonObject{{QStringLiteral("t_ms"), static_cast<double>(m_recordTimer.elapsed())},
                                      {QStringLiteral("phase"), m_resumePhase},
                                      {QStringLiteral("contentY"), gridContentY()},
                                      {QStringLiteral("visible"), visibleNow},
                                      {QStringLiteral("playing"), playing},
                                      {QStringLiteral("frame"), frame}});
        // Keep capturing through "out" while the whole card is still inside the grid:
        // the true pre-cull frame is the last one shown before the card leaves, not the
        // last one from before the scroll started (playback continues while scrolling out).
        const bool fullyInside = cardFullyInsideGrid(card, m_grid);
        if ((m_resumePhase == QLatin1StringView("pre") || m_resumePhase == QLatin1StringView("out")) && fullyInside
            && playing) {
            m_preCullGrab = crop;
            m_preCullFrame = frame;
        }
        if (m_resumePhase == QLatin1StringView("returning") && m_resumeSettled && fullyInside && playing
            && m_resumeGrab.isNull()) {
            m_resumeGrab = crop;
            m_resumeFrame = frame;
        }
        if (m_recordTimer.elapsed() - m_lastFrameSaveMs >= kFrameSaveIntervalMs) {
            m_lastFrameSaveMs = m_recordTimer.elapsed();
            const QString name =
                QStringLiteral("%1_%2.png").arg(m_resumePhase).arg(m_frameSaveCount++, 4, 10, QLatin1Char('0'));
            crop.save(QDir(m_outDir).filePath(name));
        }
    }

    bool scrollResumeUntil(const std::function<bool()> &done) {
        const QPointF centre = gridCentre();
        const int angle = m_resumePhase == QLatin1StringView("out") ? -kAngleDeltaY : kAngleDeltaY;
        const int pixel = m_resumePhase == QLatin1StringView("out") ? -kPixelDeltaY : kPixelDeltaY;
        for (int i = 0; i < kMaxScrollNotches; ++i) {
            if (done()) {
                return true;
            }
            sendWheel(centre, angle, pixel);
            pumpBackend(kNotchIntervalMs);
        }
        return done();
    }

    int runResume() {
        if (!waitForHome()) {
            return finish("resume", false, QStringLiteral("setup=grid-not-ready"), {});
        }
        const double minY = m_grid->property("originY").toDouble() - m_grid->property("topMargin").toDouble();
        const double beforeProbeY = gridContentY();
        sendWheel(gridCentre(), kAngleDeltaY, kPixelDeltaY);
        pumpBackend(kAwaySettleMs);
        const bool positiveIsUp = gridContentY() < beforeProbeY - kEpsilonPx;
        const int upAngle = positiveIsUp ? kAngleDeltaY : -kAngleDeltaY;
        const int upPixel = positiveIsUp ? kPixelDeltaY : -kPixelDeltaY;
        for (int i = 0; i < kMaxScrollNotches && gridContentY() > minY + kEpsilonPx; ++i) {
            sendWheel(gridCentre(), upAngle, upPixel);
            pumpBackend(kNotchIntervalMs);
        }
        pumpBackend(kSettleMs);
        // Parked pooled delegates share the top-left corner, so pick by model index, not by position.
        for (QQuickItem *card : cardsIn(m_grid)) {
            if (card->property("index").toInt() == kResumeCardIndex && cardIntersectsGrid(card, m_grid)) {
                m_resumeFolderId = card->property("folderId").toString();
                break;
            }
        }
        if (m_resumeFolderId.isEmpty()) {
            QStringList visibleIds;
            for (QQuickItem *card : visibleCards(m_grid)) {
                visibleIds.append(card->property("folderId").toString());
            }
            return finish("resume", false,
                          QStringLiteral("setup=resume-card-not-found index=%1 contentY=%2 minY=%3 visible=%4")
                              .arg(kResumeCardIndex)
                              .arg(gridContentY(), 0, 'f', 1)
                              .arg(minY, 0, 'f', 1)
                              .arg(visibleIds.join(QStringLiteral(","))),
                          {});
        }
        m_resumePhase = QStringLiteral("pre");
        m_timeline = QJsonArray{};
        m_reentrySamples = QJsonArray{};
        m_reentryStarted = false;
        m_reentryFirstOpacity = -1.0;
        m_resumeRecording = true;
        m_recordTimer.start();
        m_lastFrameSaveMs = -kFrameSaveIntervalMs;

        const bool playing = waitFor(
            [this] {
                QQuickItem *card = findCardByFolder(m_resumeFolderId);
                QQuickItem *preview = card != nullptr ? findPreview(card) : nullptr;
                return preview != nullptr && preview->property("playing").toBool()
                       && preview->property("frameCount").toInt() == kGifFrames;
            },
            kWaitTimeoutMs);
        if (!playing) {
            m_resumeRecording = false;
            return finish("resume", false, QStringLiteral("setup=preview-not-playing folder=%1").arg(m_resumeFolderId),
                          QJsonObject{{QStringLiteral("scenario"), QStringLiteral("resume")},
                                      {QStringLiteral("folderId"), m_resumeFolderId},
                                      {QStringLiteral("samples"), m_timeline}});
        }
        const bool advanced = waitFor(
                                  [this] {
                                      QQuickItem *card = findCardByFolder(m_resumeFolderId);
                                      QQuickItem *preview = card != nullptr ? findPreview(card) : nullptr;
                                      if (preview == nullptr || !preview->property("playing").toBool()) {
                                          return false;
                                      }
                                      const int frame = preview->property("currentFrame").toInt();
                                      if (m_resumeSeenFrame < 0) {
                                          m_resumeSeenFrame = frame;
                                          return false;
                                      }
                                      return frame != m_resumeSeenFrame;
                                  },
                                  kWaitTimeoutMs)
                              // The flip that satisfies "advanced" happens after the last pre grab, so wait
                              // for a fresh grab of the new frame before scrolling out; otherwise the
                              // comparison is against the previous frame by construction.
                              && waitFor(
                                  [this] {
                                      QQuickItem *card = findCardByFolder(m_resumeFolderId);
                                      QQuickItem *preview = card != nullptr ? findPreview(card) : nullptr;
                                      return preview != nullptr && preview->property("playing").toBool()
                                             && !m_preCullGrab.isNull()
                                             && m_preCullFrame == preview->property("currentFrame").toInt();
                                  },
                                  kWaitTimeoutMs);
        const double startY = gridContentY();

        m_resumePhase = QStringLiteral("out");
        const bool outDone = scrollResumeUntil([this] {
            QQuickItem *card = findCardByFolder(m_resumeFolderId);
            return card == nullptr || !cardIntersectsGrid(card, m_grid);
        });
        for (int i = 0; i < kAwayExtraNotches; ++i) {
            sendWheel(gridCentre(), -kAngleDeltaY, -kPixelDeltaY);
            pumpBackend(kNotchIntervalMs);
        }
        m_resumePhase = QStringLiteral("away");
        pumpBackend(kAwaySettleMs);
        m_resumeGrab = QImage();
        m_resumePhase = QStringLiteral("returning");
        const bool backDone = scrollResumeUntil([this, startY] {
            QQuickItem *card = findCardByFolder(m_resumeFolderId);
            return card != nullptr && cardIntersectsGrid(card, m_grid) && gridContentY() <= startY + kPixelDeltaY;
        });
        pumpBackend(400);
        m_resumeSettled = true;
        const bool resumed = backDone
                             && waitFor(
                                 [this] {
                                     QQuickItem *card = findCardByFolder(m_resumeFolderId);
                                     QQuickItem *preview = card != nullptr ? findPreview(card) : nullptr;
                                     return preview != nullptr && preview->property("playing").toBool();
                                 },
                                 kWaitTimeoutMs);
        pumpBackend(300);
        m_resumeRecording = false;
        saveGrab(QStringLiteral("frame_final.png"));

        double bestDiff = 1e9;
        double diffAtZero = 1e9;
        int bestDx = 0;
        int bestDy = 0;
        if (!m_preCullGrab.isNull() && !m_resumeGrab.isNull()) {
            for (int dy = -kOffsetSearchPx; dy <= kOffsetSearchPx; ++dy) {
                for (int dx = -kOffsetSearchPx; dx <= kOffsetSearchPx; ++dx) {
                    const double diff = meanAbsDiff(m_preCullGrab, m_resumeGrab, dx, dy);
                    if (dx == 0 && dy == 0) {
                        diffAtZero = diff;
                    }
                    if (diff < bestDiff) {
                        bestDiff = diff;
                        bestDx = dx;
                        bestDy = dy;
                    }
                }
            }
            m_preCullGrab.save(QDir(m_outDir).filePath(QStringLiteral("pre_cull_card.png")));
            m_resumeGrab.save(QDir(m_outDir).filePath(QStringLiteral("resumed_card.png")));
        }
        const bool frameContinues = m_preCullFrame >= 0 && m_resumeFrame == m_preCullFrame;
        const bool pixelsOk = bestDx == 0 && bestDy == 0 && diffAtZero <= kPixelTolerance;
        bool reentryFlash = false;
        bool reentrySawHigh = false;
        double reentryMaxOpacity = 0.0;
        int reentryFrames = 0;
        for (const QJsonValue &value : m_reentrySamples) {
            const QJsonObject entry = value.toObject();
            if (!entry.value(QStringLiteral("intersects")).toBool()) {
                continue;
            }
            ++reentryFrames;
            const double opacity = entry.value(QStringLiteral("opacity")).toDouble();
            reentryMaxOpacity = qMax(reentryMaxOpacity, opacity);
            if (opacity > kReentryFlashHighOpacity) {
                reentrySawHigh = true;
            } else if (reentrySawHigh && opacity < kReentryFlashLowOpacity) {
                reentryFlash = true;
            }
        }
        const bool reentryOk = m_reentryStarted && m_reentryFirstOpacity >= 0.0
                               && m_reentryFirstOpacity <= kReentryFirstFrameMaxOpacity && !reentryFlash
                               && reentryMaxOpacity >= kReentrySettledOpacity;
        const bool pass = outDone && backDone && resumed && advanced && frameContinues && pixelsOk && reentryOk;
        const QString numbers =
            QStringLiteral(
                "folder=%1 startY=%2 finalY=%3 preFrame=%4 resumeFrame=%5 frameContinues=%6 bestOffset=(%7,%8) "
                "diffAtZero=%9 bestDiff=%10 playingBefore=%11 advanced=%12 out=%13 back=%14 resumed=%15 "
                "reentryFirst=%16 reentryFlash=%17 reentryFrames=%18 reentryMax=%19 reentryOk=%20 reentrySamples=%21")
                .arg(m_resumeFolderId)
                .arg(startY, 0, 'f', 1)
                .arg(gridContentY(), 0, 'f', 1)
                .arg(m_preCullFrame)
                .arg(m_resumeFrame)
                .arg(frameContinues)
                .arg(bestDx)
                .arg(bestDy)
                .arg(diffAtZero, 0, 'f', 2)
                .arg(bestDiff, 0, 'f', 2)
                .arg(playing)
                .arg(advanced)
                .arg(outDone)
                .arg(backDone)
                .arg(resumed)
                .arg(m_reentryFirstOpacity, 0, 'f', 3)
                .arg(reentryFlash)
                .arg(reentryFrames)
                .arg(reentryMaxOpacity, 0, 'f', 3)
                .arg(reentryOk)
                .arg(m_reentrySamples.size());
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("resume"));
        report.insert(QStringLiteral("folderId"), m_resumeFolderId);
        report.insert(QStringLiteral("gifFrameMs"), m_gifFrameMs);
        report.insert(QStringLiteral("startY"), startY);
        report.insert(QStringLiteral("finalY"), gridContentY());
        report.insert(QStringLiteral("preFrame"), m_preCullFrame);
        report.insert(QStringLiteral("resumeFrame"), m_resumeFrame);
        report.insert(QStringLiteral("frameContinues"), frameContinues);
        report.insert(QStringLiteral("bestDx"), bestDx);
        report.insert(QStringLiteral("bestDy"), bestDy);
        report.insert(QStringLiteral("diffAtZero"), diffAtZero);
        report.insert(QStringLiteral("bestDiff"), bestDiff);
        report.insert(QStringLiteral("advanced"), advanced);
        report.insert(QStringLiteral("out"), outDone);
        report.insert(QStringLiteral("back"), backDone);
        report.insert(QStringLiteral("resumed"), resumed);
        report.insert(QStringLiteral("reentryFirstOpacity"), m_reentryFirstOpacity);
        report.insert(QStringLiteral("reentryFlash"), reentryFlash);
        report.insert(QStringLiteral("reentryFrames"), reentryFrames);
        report.insert(QStringLiteral("reentryMaxOpacity"), reentryMaxOpacity);
        report.insert(QStringLiteral("reentryOk"), reentryOk);
        report.insert(QStringLiteral("reentrySamples"), m_reentrySamples);
        report.insert(QStringLiteral("pass"), pass);
        report.insert(QStringLiteral("samples"), m_timeline);
        return finish("resume", pass, numbers, report);
    }

    void clickItemCentre(QQuickItem *item) {
        const QPointF centre = item->mapToScene(QPointF(item->width() / 2.0, item->height() / 2.0));
        QTest::mouseClick(m_window, Qt::LeftButton, Qt::NoModifier, centre.toPoint());
    }

    QStringList visibleTexts() {
        QStringList texts;
        QList<QQuickItem *> items;
        collectItems(
            m_window->contentItem(),
            [](QQuickItem *item) {
                return isTextItem(item) && effectivelyVisible(item) && item->width() > 0
                       && !item->property("text").toString().trimmed().isEmpty();
            },
            items);
        for (QQuickItem *item : items) {
            const QString text = item->property("text").toString();
            if (text.size() == 1 && text.at(0).unicode() >= 0xE000) {
                continue;
            }
            texts.append(text);
        }
        return texts;
    }

    int runWorkshop() {
        if (!waitForHome()) {
            return finish("workshop", false, QStringLiteral("setup=home-not-ready"), {});
        }
        QList<QQuickItem *> icons;
        collectItems(
            m_window->contentItem(),
            [](QQuickItem *item) {
                return item->property("name").toString() == QLatin1StringView("storefront") && effectivelyVisible(item);
            },
            icons);
        if (icons.isEmpty()) {
            return finish("workshop", false, QStringLiteral("setup=workshop-nav-not-found"), {});
        }
        clickItemCentre(icons.constFirst());
        QObject *model = m_engine->singletonInstance<QObject *>(QString::fromLatin1(kModuleUri),
                                                                QString::fromLatin1(kWorkshopModelType));
        const bool loaded =
            model != nullptr && waitFor([model] { return model->property("count").toInt() >= 3; }, kWaitTimeoutMs);
        pumpBackend(kSettleMs);
        m_grid = findCardGrid(m_window->contentItem());
        if (!loaded || m_grid == nullptr) {
            return finish("workshop", false,
                          QStringLiteral("setup=workshop-items-not-loaded count=%1")
                              .arg(model != nullptr ? model->property("count").toInt() : -1),
                          {});
        }
        QList<QQuickItem *> workshopCards;
        for (QQuickItem *card : visibleCards(m_grid)) {
            if (card->property("isWorkshop").toBool()) {
                workshopCards.append(card);
            }
        }
        if (workshopCards.isEmpty()) {
            return finish("workshop", false, QStringLiteral("setup=no-workshop-card"), {});
        }
        clickItemCentre(workshopCards.constFirst());
        waitFor([this] { return visibleTexts().contains(QString::fromLatin1(kSteamTitle1)); }, kWaitTimeoutMs);
        pumpBackend(400);

        saveGrab(QStringLiteral("frame_final.png"));
        const QStringList texts = visibleTexts();
        const QString joined = texts.join(QLatin1Char('\n'));
        const bool titleOk = texts.contains(QString::fromLatin1(kSteamTitle1));
        const bool authorOk = joined.contains(QString::fromLatin1(kSteamAuthor));
        const bool descriptionOk = joined.contains(QString::fromLatin1(kSteamDescription));
        const bool tagsOk = texts.contains(QStringLiteral("Nature")) && texts.contains(QStringLiteral("Scenery"));

        QList<QQuickItem *> markdownItems;
        collectItems(
            m_window->contentItem(),
            [](QQuickItem *item) { return item->metaObject()->indexOfProperty("markdown") >= 0; }, markdownItems);
        QJsonArray markdownDump;
        for (QQuickItem *item : markdownItems) {
            markdownDump.append(
                QJsonObject{{QStringLiteral("markdown"), item->property("markdown").toString()},
                            {QStringLiteral("text"), item->property("text").toString()},
                            {QStringLiteral("className"), QString::fromLatin1(item->metaObject()->className())},
                            {QStringLiteral("width"), item->width()},
                            {QStringLiteral("height"), item->height()},
                            {QStringLiteral("visible"), effectivelyVisible(item)}});
        }

        QList<QQuickItem *> applyButtons;
        collectItems(
            m_window->contentItem(),
            [](QQuickItem *item) {
                return item->metaObject()->indexOfProperty("installed") >= 0
                       && item->metaObject()->indexOfProperty("wallpaperId") >= 0 && effectivelyVisible(item);
            },
            applyButtons);
        const bool applyFound = !applyButtons.isEmpty();
        const bool applyEnabled = applyFound && applyButtons.constFirst()->property("enabled").toBool();
        const bool applyInstalled = applyFound && applyButtons.constFirst()->property("installed").toBool();
        const bool pass = titleOk && authorOk && descriptionOk && tagsOk;

        const QString numbers =
            QStringLiteral("count=%1 title=%2 author=%3 description=%4 tags=%5 texts=%6 applyFound=%7 applyEnabled=%8 "
                           "applyInstalled=%9")
                .arg(model->property("count").toInt())
                .arg(titleOk)
                .arg(authorOk)
                .arg(descriptionOk)
                .arg(tagsOk)
                .arg(texts.size())
                .arg(applyFound)
                .arg(applyEnabled)
                .arg(applyInstalled);
        QJsonArray textArray;
        for (const QString &text : texts) {
            textArray.append(text);
        }
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("workshop"));
        report.insert(QStringLiteral("count"), model->property("count").toInt());
        report.insert(QStringLiteral("titleOk"), titleOk);
        report.insert(QStringLiteral("authorOk"), authorOk);
        report.insert(QStringLiteral("descriptionOk"), descriptionOk);
        report.insert(QStringLiteral("tagsOk"), tagsOk);
        report.insert(QStringLiteral("applyFound"), applyFound);
        report.insert(QStringLiteral("applyEnabled"), applyEnabled);
        report.insert(QStringLiteral("applyInstalled"), applyInstalled);
        report.insert(QStringLiteral("pass"), pass);
        report.insert(QStringLiteral("texts"), textArray);
        report.insert(QStringLiteral("markdownItems"), markdownDump);
        return finish("workshop", pass, numbers, report);
    }

    int runWorkshopGif() {
        constexpr int kSampleMs = 1000;
        constexpr int kSampleStepMs = 50;
        constexpr int kMinDistinctFrames = 3;
        if (!waitForHome()) {
            return finish("workshopgif", false, QStringLiteral("setup=home-not-ready"), {});
        }
        QList<QQuickItem *> icons;
        collectItems(
            m_window->contentItem(),
            [](QQuickItem *item) {
                return item->property("name").toString() == QLatin1StringView("storefront") && effectivelyVisible(item);
            },
            icons);
        if (icons.isEmpty()) {
            return finish("workshopgif", false, QStringLiteral("setup=workshop-nav-not-found"), {});
        }
        clickItemCentre(icons.constFirst());
        QObject *model = m_engine->singletonInstance<QObject *>(QString::fromLatin1(kModuleUri),
                                                                QString::fromLatin1(kWorkshopModelType));
        const bool loaded =
            model != nullptr && waitFor([model] { return model->property("count").toInt() >= 3; }, kWaitTimeoutMs);
        pumpBackend(kSettleMs);
        m_grid = findCardGrid(m_window->contentItem());
        if (!loaded || m_grid == nullptr) {
            return finish("workshopgif", false,
                          QStringLiteral("setup=workshop-items-not-loaded count=%1")
                              .arg(model != nullptr ? model->property("count").toInt() : -1),
                          {});
        }
        QQuickItem *card = nullptr;
        for (QQuickItem *candidate : visibleCards(m_grid)) {
            if (candidate->property("isWorkshop").toBool()) {
                card = candidate;
                break;
            }
        }
        if (card == nullptr) {
            return finish("workshopgif", false, QStringLiteral("setup=no-visible-workshop-card"), {});
        }
        QQuickItem *preview = findPreview(card);
        const bool playing = preview != nullptr
                             && waitFor(
                                 [preview] {
                                     return preview->property("playing").toBool()
                                            && preview->property("frameCount").toInt() >= kMinDistinctFrames;
                                 },
                                 kWaitTimeoutMs);
        if (!playing) {
            return finish("workshopgif", false,
                          QStringLiteral("setup=gif-not-playing folder=%1").arg(card->property("folderId").toString()),
                          QJsonObject{{QStringLiteral("scenario"), QStringLiteral("workshopgif")},
                                      {QStringLiteral("folderId"), card->property("folderId").toString()},
                                      {QStringLiteral("frameCount"),
                                       preview != nullptr ? preview->property("frameCount").toInt() : -1}});
        }
        const int frameCount = preview->property("frameCount").toInt();
        QSet<int> seen;
        QElapsedTimer sampleTimer;
        sampleTimer.start();
        while (sampleTimer.elapsed() < kSampleMs) {
            pumpBackend(kSampleStepMs);
            if (preview->property("playing").toBool()) {
                seen.insert(preview->property("currentFrame").toInt());
            }
        }
        saveGrab(QStringLiteral("frame_final.png"));
        const bool pass = seen.size() >= kMinDistinctFrames;
        const QString numbers = QStringLiteral("folder=%1 frameCount=%2 distinctFrames=%3")
                                    .arg(card->property("folderId").toString())
                                    .arg(frameCount)
                                    .arg(seen.size());
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("workshopgif"));
        report.insert(QStringLiteral("folderId"), card->property("folderId").toString());
        report.insert(QStringLiteral("frameCount"), frameCount);
        report.insert(QStringLiteral("distinctFrames"), seen.size());
        report.insert(QStringLiteral("pass"), pass);
        return finish("workshopgif", pass, numbers, report);
    }

    int runShimmer() {
        if (!waitForHome()) {
            return finish("shimmer", false, QStringLiteral("setup=home-not-ready"), {});
        }
        QList<QQuickItem *> icons;
        collectItems(
            m_window->contentItem(),
            [](QQuickItem *item) {
                return item->property("name").toString() == QLatin1StringView("storefront") && effectivelyVisible(item);
            },
            icons);
        if (icons.isEmpty()) {
            return finish("shimmer", false, QStringLiteral("setup=workshop-nav-not-found"), {});
        }
        clickItemCentre(icons.constFirst());
        QObject *model = m_engine->singletonInstance<QObject *>(QString::fromLatin1(kModuleUri),
                                                                QString::fromLatin1(kWorkshopModelType));
        const bool loaded =
            model != nullptr && waitFor([model] { return model->property("count").toInt() >= 3; }, kWaitTimeoutMs);
        pumpBackend(kSettleMs);
        m_grid = findCardGrid(m_window->contentItem());
        if (!loaded || m_grid == nullptr) {
            return finish("shimmer", false,
                          QStringLiteral("setup=workshop-items-not-loaded count=%1")
                              .arg(model != nullptr ? model->property("count").toInt() : -1),
                          {});
        }
        QString folderId;
        const bool cardVisible = waitFor(
            [this, &folderId] {
                for (QQuickItem *card : visibleCards(m_grid)) {
                    if (card->property("isWorkshop").toBool()) {
                        folderId = card->property("folderId").toString();
                        return true;
                    }
                }
                return false;
            },
            kWaitTimeoutMs);
        if (!cardVisible) {
            return finish("shimmer", false, QStringLiteral("setup=no-visible-workshop-card"), {});
        }

        m_timeline = QJsonArray{};
        bool sawLoading = false;
        bool sawHidden = false;
        double bandMinX = 0;
        double bandMaxX = 0;
        bool bandSampled = false;
        QElapsedTimer sampleTimer;
        sampleTimer.start();
        while (sampleTimer.elapsed() < kWaitTimeoutMs) {
            pumpBackend(kShimmerSampleMs);
            QQuickItem *card = nullptr;
            for (QQuickItem *candidate : visibleCards(m_grid)) {
                if (candidate->property("folderId").toString() == folderId) {
                    card = candidate;
                    break;
                }
            }
            if (card == nullptr) {
                continue;
            }
            QQuickItem *skeleton = findByObjectName(card, "cardSkeleton");
            QQuickItem *band = skeleton != nullptr ? findByObjectName(skeleton, "cardSkeletonShimmer") : nullptr;
            const bool ready = card->property("imageReady").toBool();
            const bool skeletonVisible = skeleton != nullptr && skeleton->isVisible();
            const bool animating = skeleton != nullptr && skeleton->property("animating").toBool();
            m_timeline.append(QJsonObject{{QStringLiteral("t_ms"), static_cast<double>(sampleTimer.elapsed())},
                                          {QStringLiteral("imageReady"), ready},
                                          {QStringLiteral("skeletonVisible"), skeletonVisible},
                                          {QStringLiteral("animating"), animating},
                                          {QStringLiteral("bandX"), band != nullptr ? band->x() : 0}});
            if (!ready && skeletonVisible && animating) {
                sawLoading = true;
                if (band != nullptr) {
                    if (!bandSampled) {
                        bandMinX = bandMaxX = band->x();
                        bandSampled = true;
                    } else {
                        bandMinX = qMin(bandMinX, band->x());
                        bandMaxX = qMax(bandMaxX, band->x());
                    }
                }
            }
            if (ready && !skeletonVisible) {
                sawHidden = true;
                break;
            }
        }
        saveGrab(QStringLiteral("frame_final.png"));
        const double bandMove = bandSampled ? bandMaxX - bandMinX : 0;
        const bool pass = sawLoading && bandMove >= kShimmerBandMinMovePx && sawHidden;
        const QString numbers = QStringLiteral("folder=%1 samples=%2 sawLoading=%3 bandMove=%4 sawHidden=%5")
                                    .arg(folderId)
                                    .arg(m_timeline.size())
                                    .arg(sawLoading)
                                    .arg(bandMove, 0, 'f', 1)
                                    .arg(sawHidden);
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("shimmer"));
        report.insert(QStringLiteral("folderId"), folderId);
        report.insert(QStringLiteral("samples"), m_timeline.size());
        report.insert(QStringLiteral("sawLoading"), sawLoading);
        report.insert(QStringLiteral("bandMove"), bandMove);
        report.insert(QStringLiteral("sawHidden"), sawHidden);
        report.insert(QStringLiteral("pass"), pass);
        report.insert(QStringLiteral("timeline"), m_timeline);
        return finish("shimmer", pass, numbers, report);
    }

    struct PageTransitionStats {
        int intermediateFrames = 0;
        int enterIntermediateFrames = 0;
        int enterStaggeredFrames = 0;
        int enterScaleFrames = 0;
        int earlyReplacements = 0;
        int emptyWithoutSpinner = 0;
        int waitingSpinnerFrames = 0;
        bool sawNew = false;
        double finalNewOpacity = 0.0;
        QJsonArray enterSamples;
        bool pass = false;
    };

    void beginWorkshopFrameRecording(QQuickItem *view, bool listMode, const QSet<QString> &preExistingIds) {
        m_recordingView = view;
        m_recordingListMode = listMode;
        m_preExistingIds = preExistingIds;
        m_newCardSeen.clear();
        m_newCardMaxOpacity.clear();
        m_newCardMaxScale.clear();
        m_firstFrameFlashes = 0;
        m_firstFrameScaleFlashes = 0;
        m_opacityDecreases = 0;
        m_scaleDecreases = 0;
        m_workshopFrames = QJsonArray{};
        m_workshopFrameRecording = true;
        m_workshopRecordTimer.start();
    }

    void stopWorkshopFrameRecording() {
        pumpBackend(kWorkshopPageSampleMs);
        m_workshopFrameRecording = false;
    }

    void recordWorkshopFrame() {
        if (!m_workshopFrameRecording || m_window == nullptr) {
            return;
        }
        QQuickItem *view = m_recordingView.data();
        if (view == nullptr) {
            view = findWorkshopView(m_window->contentItem(), m_recordingListMode);
        }
        if (view == nullptr) {
            return;
        }
        QQuickItem *content = qvariant_cast<QQuickItem *>(view->property("contentItem"));
        QJsonObject cardsJson;
        for (QQuickItem *card : cardsIn(view)) {
            if (!card->property("isWorkshop").toBool()) {
                continue;
            }
            const QString folderId = card->property("folderId").toString();
            if (folderId.isEmpty() || m_preExistingIds.contains(folderId)) {
                continue;
            }
            const double opacity = cardLocalOpacity(card, content);
            const double scale = cardLocalScale(card, content);
            if (!m_newCardSeen.contains(folderId)) {
                m_newCardSeen.insert(folderId);
                if (opacity > kFirstFrameOpacityMax) {
                    ++m_firstFrameFlashes;
                }
                if (scale > 1.0 - kOpacityEps) {
                    ++m_firstFrameScaleFlashes;
                }
            } else {
                if (opacity < m_newCardMaxOpacity.value(folderId) - kOpacityEps) {
                    ++m_opacityDecreases;
                }
                if (scale < m_newCardMaxScale.value(folderId) - kOpacityEps) {
                    ++m_scaleDecreases;
                }
            }
            m_newCardMaxOpacity.insert(folderId, qMax(m_newCardMaxOpacity.value(folderId), opacity));
            m_newCardMaxScale.insert(folderId, qMax(m_newCardMaxScale.value(folderId), scale));
            cardsJson.insert(folderId, QJsonArray{opacity, scale});
        }
        if (!cardsJson.isEmpty()) {
            m_workshopFrames.append(
                QJsonObject{{QStringLiteral("t_ms"), static_cast<double>(m_workshopRecordTimer.elapsed())},
                            {QStringLiteral("cards"), cardsJson}});
        }
    }

    QQuickItem *findTextButton(const QString &text) {
        QList<QQuickItem *> found;
        collectItems(
            m_window->contentItem(),
            [&text](QQuickItem *item) {
                return isTextItem(item) && item->property("text").toString() == text && effectivelyVisible(item);
            },
            found);
        return found.isEmpty() ? nullptr : found.constFirst();
    }

    QSet<QString> workshopIdsIn(QQuickItem *view) {
        QSet<QString> ids;
        for (QQuickItem *card : visibleCards(view)) {
            if (card->property("isWorkshop").toBool()) {
                ids.insert(card->property("folderId").toString());
            }
        }
        return ids;
    }

    PageTransitionStats samplePageTransition(const QSet<QString> &oldIds, const QString &firstNewId,
                                             bool requireWaitingSpinner) {
        PageTransitionStats stats;
        QQuickItem *content =
            qvariant_cast<QQuickItem *>(m_grid != nullptr ? m_grid->property("contentItem") : QVariant());
        QElapsedTimer sampleTimer;
        sampleTimer.start();
        while (sampleTimer.elapsed() < kWaitTimeoutMs) {
            pumpBackend(kWorkshopPageSampleMs);
            bool oldPresent = false;
            bool anyIntermediate = false;
            double oldMaxOpacity = 0.0;
            bool newPresent = false;
            double newMaxOpacity = 0.0;
            QMap<QString, QJsonArray> newCards;
            for (QQuickItem *card : cardsIn(m_grid)) {
                if (!card->property("isWorkshop").toBool()) {
                    continue;
                }
                const QString folderId = card->property("folderId").toString();
                const double opacity = cardLocalOpacity(card, content);
                if (oldIds.contains(folderId)) {
                    oldPresent = true;
                    oldMaxOpacity = qMax(oldMaxOpacity, opacity);
                    if (opacity > kOpacityEps && opacity < 1.0 - kOpacityEps) {
                        anyIntermediate = true;
                    }
                } else {
                    newCards.insert(folderId, QJsonArray{opacity, cardLocalScale(card, content)});
                    if (folderId == firstNewId) {
                        newPresent = true;
                        newMaxOpacity = qMax(newMaxOpacity, opacity);
                    }
                }
            }
            if (!newCards.isEmpty()) {
                bool anyEnterIntermediate = false;
                bool anyEnterScale = false;
                double minOpacity = 1.0;
                double maxOpacity = 0.0;
                for (auto it = newCards.constBegin(); it != newCards.constEnd(); ++it) {
                    const double opacity = it.value().at(0).toDouble();
                    const double scale = it.value().at(1).toDouble();
                    if (opacity > kOpacityEps && opacity < 1.0 - kOpacityEps) {
                        anyEnterIntermediate = true;
                    }
                    if (scale > kOpacityEps && scale < 1.0 - kOpacityEps) {
                        anyEnterScale = true;
                    }
                    minOpacity = qMin(minOpacity, opacity);
                    maxOpacity = qMax(maxOpacity, opacity);
                }
                if (anyEnterIntermediate) {
                    ++stats.enterIntermediateFrames;
                }
                if (anyEnterScale) {
                    ++stats.enterScaleFrames;
                }
                if (newCards.size() >= 2 && maxOpacity - minOpacity > kEnterStaggerEps) {
                    ++stats.enterStaggeredFrames;
                }
                QJsonObject sample;
                QJsonObject cardsJson;
                for (auto it = newCards.constBegin(); it != newCards.constEnd(); ++it) {
                    cardsJson.insert(it.key(), it.value());
                }
                sample.insert(QStringLiteral("cards"), cardsJson);
                stats.enterSamples.append(sample);
            }
            if (anyIntermediate) {
                ++stats.intermediateFrames;
            }
            if (newPresent) {
                stats.sawNew = true;
                if (oldPresent && oldMaxOpacity > kOpacityEps) {
                    ++stats.earlyReplacements;
                }
            }
            const bool spinner = transitionSpinnerVisible(m_window->contentItem());
            if (!oldPresent && !newPresent && !spinner) {
                ++stats.emptyWithoutSpinner;
            }
            bool awaiting = false;
            for (QQuickItem *current = m_grid; current != nullptr; current = current->parentItem()) {
                if (current->metaObject()->indexOfProperty("awaitingData") >= 0) {
                    awaiting = current->property("awaitingData").toBool();
                    break;
                }
            }
            if (awaiting) {
                if (spinner) {
                    ++stats.waitingSpinnerFrames;
                } else {
                    ++stats.emptyWithoutSpinner;
                }
            }
            stats.finalNewOpacity = newMaxOpacity;
            if (stats.sawNew && newMaxOpacity > 1.0 - kOpacityEps && stats.enterIntermediateFrames >= 1) {
                break;
            }
        }
        stats.pass = stats.intermediateFrames >= 3 && stats.enterIntermediateFrames >= 3
                     && stats.enterStaggeredFrames >= 1 && stats.enterScaleFrames >= 3 && stats.earlyReplacements == 0
                     && stats.emptyWithoutSpinner == 0 && stats.sawNew && stats.finalNewOpacity > 1.0 - kOpacityEps
                     && (!requireWaitingSpinner || stats.waitingSpinnerFrames >= kMinWaitingSpinnerFrames);
        return stats;
    }

    static QString pageStatsNumbers(const QString &prefix, const PageTransitionStats &stats) {
        return QStringLiteral("%1 intermediateFrames=%2 enterIntermediateFrames=%3 enterStaggeredFrames=%4 "
                              "enterScaleFrames=%5 earlyReplacements=%6 emptyWithoutSpinner=%7 "
                              "waitingSpinnerFrames=%8 sawNew=%9 finalNewOpacity=%10 pass=%11")
            .arg(prefix)
            .arg(stats.intermediateFrames)
            .arg(stats.enterIntermediateFrames)
            .arg(stats.enterStaggeredFrames)
            .arg(stats.enterScaleFrames)
            .arg(stats.earlyReplacements)
            .arg(stats.emptyWithoutSpinner)
            .arg(stats.waitingSpinnerFrames)
            .arg(stats.sawNew)
            .arg(stats.finalNewOpacity, 0, 'f', 3)
            .arg(stats.pass);
    }

    void addFrameStats(int &flashes, int &scaleFlashes, int &decreases, int &scaleDecreases) {
        flashes += m_firstFrameFlashes;
        scaleFlashes += m_firstFrameScaleFlashes;
        decreases += m_opacityDecreases;
        scaleDecreases += m_scaleDecreases;
    }

    int runWorkshopPage() {
        const bool slow = m_scenario == QLatin1StringView("workshoppage-slow");
        if (!waitForHome()) {
            return finish(m_scenario, false, QStringLiteral("setup=home-not-ready"), {});
        }
        QList<QQuickItem *> icons;
        collectItems(
            m_window->contentItem(),
            [](QQuickItem *item) {
                return item->property("name").toString() == QLatin1StringView("storefront") && effectivelyVisible(item);
            },
            icons);
        if (icons.isEmpty()) {
            return finish(m_scenario, false, QStringLiteral("setup=workshop-nav-not-found"), {});
        }
        clickItemCentre(icons.constFirst());
        QObject *model = m_engine->singletonInstance<QObject *>(QString::fromLatin1(kModuleUri),
                                                                QString::fromLatin1(kWorkshopModelType));
        const bool loaded =
            model != nullptr && waitFor([model] { return model->property("count").toInt() >= 3; }, kWaitTimeoutMs);
        pumpBackend(kSettleMs);
        m_grid = findCardGrid(m_window->contentItem());
        if (!loaded || m_grid == nullptr) {
            return finish(m_scenario, false,
                          QStringLiteral("setup=workshop-items-not-loaded count=%1 delayMs=%2")
                              .arg(model != nullptr ? model->property("count").toInt() : -1)
                              .arg(m_steamDelayMs),
                          {});
        }
        const QSet<QString> oldIds = workshopIdsIn(m_grid);
        if (oldIds.isEmpty()) {
            return finish(m_scenario, false, QStringLiteral("setup=no-workshop-card"), {});
        }
        const bool settled = waitFor(
            [this, &oldIds] {
                for (QQuickItem *card : cardsIn(m_grid)) {
                    if (oldIds.contains(card->property("folderId").toString())
                        && effectiveOpacity(card) > 1.0 - kOpacityEps) {
                        return true;
                    }
                }
                return false;
            },
            kWaitTimeoutMs);
        if (!settled) {
            return finish(m_scenario, false, QStringLiteral("setup=page1-not-settled"), {});
        }

        int flashes = 0;
        int scaleFlashes = 0;
        int decreases = 0;
        int scaleDecreases = 0;
        int frameCount = 0;
        QJsonArray allFrameSamples;

        QQuickItem *nextButton = findTextButton(QStringLiteral("Next"));
        if (nextButton == nullptr) {
            return finish(m_scenario, false, QStringLiteral("setup=next-button-not-found"), {});
        }
        beginWorkshopFrameRecording(m_grid, false, oldIds);
        clickItemCentre(nextButton);
        const PageTransitionStats gridStats =
            samplePageTransition(oldIds, QString::fromLatin1(kSteamPageTwoFirstId), slow);
        stopWorkshopFrameRecording();
        addFrameStats(flashes, scaleFlashes, decreases, scaleDecreases);
        frameCount += m_workshopFrames.size();
        allFrameSamples.append(m_workshopFrames);

        PageTransitionStats listStats;
        bool listPass = !slow;
        if (slow) {
            QQuickItem *listButton = findTextButton(QStringLiteral("List"));
            if (listButton == nullptr) {
                return finish(m_scenario, false, QStringLiteral("setup=list-button-not-found"), {});
            }
            clickItemCentre(listButton);
            QQuickItem *listView = nullptr;
            const bool listSettled = waitFor(
                [this, &listView] {
                    listView = findWorkshopView(m_window->contentItem(), true);
                    if (listView == nullptr) {
                        return false;
                    }
                    const QSet<QString> ids = workshopIdsIn(listView);
                    if (ids.isEmpty()) {
                        return false;
                    }
                    for (QQuickItem *card : cardsIn(listView)) {
                        if (card->property("isWorkshop").toBool() && effectiveOpacity(card) <= 1.0 - kOpacityEps) {
                            return false;
                        }
                    }
                    return true;
                },
                kWaitTimeoutMs);
            if (!listSettled || listView == nullptr) {
                return finish(m_scenario, false, QStringLiteral("setup=list-not-settled"), {});
            }
            m_grid = listView;
            const QSet<QString> listOldIds = workshopIdsIn(m_grid);
            QQuickItem *listNext = findTextButton(QStringLiteral("Next"));
            if (listNext == nullptr) {
                return finish(m_scenario, false, QStringLiteral("setup=list-next-button-not-found"), {});
            }
            beginWorkshopFrameRecording(m_grid, true, listOldIds);
            clickItemCentre(listNext);
            listStats = samplePageTransition(listOldIds, QString::fromLatin1(kSteamPageThreeFirstId), true);
            stopWorkshopFrameRecording();
            addFrameStats(flashes, scaleFlashes, decreases, scaleDecreases);
            frameCount += m_workshopFrames.size();
            allFrameSamples.append(m_workshopFrames);
            listPass = listStats.pass;
        }

        saveGrab(QStringLiteral("frame_final.png"));
        const bool frameOk = flashes == 0 && scaleFlashes == 0 && decreases == 0 && scaleDecreases == 0;
        const bool pass = gridStats.pass && listPass && frameOk;
        const QString numbers =
            QStringLiteral("delayMs=%1 oldIds=%2 %3 | list %4 | flashes=%5 scaleFlashes=%6 decreases=%7 "
                           "scaleDecreases=%8 frames=%9 page=%10")
                .arg(m_steamDelayMs)
                .arg(oldIds.size())
                .arg(pageStatsNumbers(QStringLiteral("grid"), gridStats))
                .arg(pageStatsNumbers(QStringLiteral("list"), listStats))
                .arg(flashes)
                .arg(scaleFlashes)
                .arg(decreases)
                .arg(scaleDecreases)
                .arg(frameCount)
                .arg(model != nullptr ? model->property("page").toInt() : -1);
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), m_scenario);
        report.insert(QStringLiteral("delayMs"), m_steamDelayMs);
        report.insert(QStringLiteral("flashes"), flashes);
        report.insert(QStringLiteral("scaleFlashes"), scaleFlashes);
        report.insert(QStringLiteral("decreases"), decreases);
        report.insert(QStringLiteral("scaleDecreases"), scaleDecreases);
        report.insert(QStringLiteral("frames"), allFrameSamples);
        report.insert(QStringLiteral("gridPass"), gridStats.pass);
        report.insert(QStringLiteral("listPass"), listStats.pass);
        report.insert(QStringLiteral("gridWaitingSpinnerFrames"), gridStats.waitingSpinnerFrames);
        report.insert(QStringLiteral("listWaitingSpinnerFrames"), listStats.waitingSpinnerFrames);
        report.insert(QStringLiteral("page"), model != nullptr ? model->property("page").toInt() : -1);
        report.insert(QStringLiteral("pass"), pass);
        return finish(m_scenario, pass, numbers, report);
    }

    int runWorkshopFirst() {
        if (!waitForHome()) {
            return finish(m_scenario, false, QStringLiteral("setup=home-not-ready"), {});
        }
        QList<QQuickItem *> icons;
        collectItems(
            m_window->contentItem(),
            [](QQuickItem *item) {
                return item->property("name").toString() == QLatin1StringView("storefront") && effectivelyVisible(item);
            },
            icons);
        if (icons.isEmpty()) {
            return finish(m_scenario, false, QStringLiteral("setup=workshop-nav-not-found"), {});
        }
        beginWorkshopFrameRecording(nullptr, false, {});
        clickItemCentre(icons.constFirst());

        int spinnerFrames = 0;
        int enterIntermediateFrames = 0;
        int enterScaleFrames = 0;
        int enterStaggeredFrames = 0;
        bool sawNew = false;
        double finalOpacity = 0.0;
        QElapsedTimer sampleTimer;
        sampleTimer.start();
        while (sampleTimer.elapsed() < kWaitTimeoutMs) {
            pumpBackend(kWorkshopPageSampleMs);
            if (!sawNew && anySpinnerVisible(m_window->contentItem())) {
                ++spinnerFrames;
            }
            QQuickItem *view = findWorkshopView(m_window->contentItem(), false);
            if (view == nullptr) {
                continue;
            }
            m_grid = view;
            QQuickItem *content = qvariant_cast<QQuickItem *>(view->property("contentItem"));
            QMap<QString, QJsonArray> newCards;
            for (QQuickItem *card : cardsIn(view)) {
                if (!card->property("isWorkshop").toBool()) {
                    continue;
                }
                const QString folderId = card->property("folderId").toString();
                const double opacity = cardLocalOpacity(card, content);
                newCards.insert(folderId, QJsonArray{opacity, cardLocalScale(card, content)});
                if (folderId == QLatin1StringView(kSteamPageOneFirstId)) {
                    sawNew = true;
                    finalOpacity = opacity;
                }
            }
            if (!newCards.isEmpty()) {
                bool anyEnterIntermediate = false;
                bool anyEnterScale = false;
                double minOpacity = 1.0;
                double maxOpacity = 0.0;
                for (auto it = newCards.constBegin(); it != newCards.constEnd(); ++it) {
                    const double opacity = it.value().at(0).toDouble();
                    const double scale = it.value().at(1).toDouble();
                    if (opacity > kOpacityEps && opacity < 1.0 - kOpacityEps) {
                        anyEnterIntermediate = true;
                    }
                    if (scale > kOpacityEps && scale < 1.0 - kOpacityEps) {
                        anyEnterScale = true;
                    }
                    minOpacity = qMin(minOpacity, opacity);
                    maxOpacity = qMax(maxOpacity, opacity);
                }
                if (anyEnterIntermediate) {
                    ++enterIntermediateFrames;
                }
                if (anyEnterScale) {
                    ++enterScaleFrames;
                }
                if (newCards.size() >= 2 && maxOpacity - minOpacity > kEnterStaggerEps) {
                    ++enterStaggeredFrames;
                }
            }
            if (sawNew && finalOpacity > 1.0 - kOpacityEps && enterIntermediateFrames >= 1) {
                break;
            }
        }
        stopWorkshopFrameRecording();
        saveGrab(QStringLiteral("frame_final.png"));
        const bool frameOk = m_firstFrameFlashes == 0 && m_firstFrameScaleFlashes == 0 && m_opacityDecreases == 0
                             && m_scaleDecreases == 0;
        const bool pass = spinnerFrames >= kMinWaitingSpinnerFrames && enterIntermediateFrames >= 3
                          && enterStaggeredFrames >= 1 && enterScaleFrames >= 3 && sawNew
                          && finalOpacity > 1.0 - kOpacityEps && frameOk;
        const QString numbers =
            QStringLiteral("delayMs=%1 spinnerFrames=%2 enterIntermediateFrames=%3 enterStaggeredFrames=%4 "
                           "enterScaleFrames=%5 flashes=%6 scaleFlashes=%7 decreases=%8 scaleDecreases=%9 "
                           "frames=%10 sawNew=%11 finalOpacity=%12")
                .arg(m_steamDelayMs)
                .arg(spinnerFrames)
                .arg(enterIntermediateFrames)
                .arg(enterStaggeredFrames)
                .arg(enterScaleFrames)
                .arg(m_firstFrameFlashes)
                .arg(m_firstFrameScaleFlashes)
                .arg(m_opacityDecreases)
                .arg(m_scaleDecreases)
                .arg(m_workshopFrames.size())
                .arg(sawNew)
                .arg(finalOpacity, 0, 'f', 3);
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), m_scenario);
        report.insert(QStringLiteral("delayMs"), m_steamDelayMs);
        report.insert(QStringLiteral("spinnerFrames"), spinnerFrames);
        report.insert(QStringLiteral("enterIntermediateFrames"), enterIntermediateFrames);
        report.insert(QStringLiteral("enterStaggeredFrames"), enterStaggeredFrames);
        report.insert(QStringLiteral("enterScaleFrames"), enterScaleFrames);
        report.insert(QStringLiteral("flashes"), m_firstFrameFlashes);
        report.insert(QStringLiteral("scaleFlashes"), m_firstFrameScaleFlashes);
        report.insert(QStringLiteral("decreases"), m_opacityDecreases);
        report.insert(QStringLiteral("scaleDecreases"), m_scaleDecreases);
        report.insert(QStringLiteral("frames"), m_workshopFrames);
        report.insert(QStringLiteral("sawNew"), sawNew);
        report.insert(QStringLiteral("finalOpacity"), finalOpacity);
        report.insert(QStringLiteral("pass"), pass);
        return finish(m_scenario, pass, numbers, report);
    }

    QQuickItem *findItemByObjectName(QQuickItem *root, const char *name) {
        QList<QQuickItem *> found;
        collectItems(
            root,
            [name](QQuickItem *item) { return item->property("objectName").toString() == QLatin1StringView(name); },
            found);
        return found.isEmpty() ? nullptr : found.constFirst();
    }

    bool ensureSidebarItems() {
        if (m_sidebarShell == nullptr) {
            m_sidebarShell = findItemByObjectName(m_window->contentItem(), "sidebarShell");
        }
        if (m_sidebarBody == nullptr) {
            m_sidebarBody = findItemByObjectName(m_window->contentItem(), "sidebarBody");
        }
        if (m_sidebarSwap == nullptr) {
            m_sidebarSwap = findItemByObjectName(m_window->contentItem(), "sidebarSwapItem");
        }
        return m_sidebarShell != nullptr && m_sidebarBody != nullptr && m_sidebarSwap != nullptr;
    }

    QString sidebarTitleText() {
        if (m_sidebarBody == nullptr) {
            return QString();
        }
        QList<QQuickItem *> found;
        collectItems(
            m_sidebarBody,
            [this](QQuickItem *item) {
                return isTextItem(item) && m_sidebarTitles.contains(item->property("text").toString());
            },
            found);
        return found.isEmpty() ? QString() : found.constFirst()->property("text").toString();
    }

    bool sidebarSettled(const QString &title) {
        return ensureSidebarItems() && sidebarTitleText() == title && m_sidebarSwap->opacity() >= 0.999
               && m_sidebarShell->property("swapPhase").toString() == QLatin1StringView("idle");
    }

    // Warp-transition delegates can overlap the clicked card, so a synthetic click may select a
    // neighbouring wallpaper; callers read back the title that actually settled instead.
    bool sidebarSettledToNewTitle(const QString &previousTitle) {
        if (!ensureSidebarItems()) {
            return false;
        }
        const QString title = sidebarTitleText();
        return !title.isEmpty() && title != previousTitle && m_sidebarSwap->opacity() >= 0.999
               && m_sidebarShell->property("swapPhase").toString() == QLatin1StringView("idle");
    }

    QQuickItem *visibleCardByFolderId(const QString &folderId) {
        m_grid = findCardGrid(m_window->contentItem());
        if (m_grid == nullptr) {
            return nullptr;
        }
        for (QQuickItem *card : visibleCards(m_grid)) {
            if (card->property("folderId").toString() == folderId) {
                return card;
            }
        }
        return nullptr;
    }

    // Opening the sidebar narrows the grid and reflows cards, so picks after the first happen once it settles.
    QStringList fullyVisibleFolderIds(const QStringList &excluded) {
        QStringList ids;
        m_grid = findCardGrid(m_window->contentItem());
        if (m_grid == nullptr) {
            return ids;
        }
        for (QQuickItem *card : visibleCards(m_grid)) {
            const QString folderId = card->property("folderId").toString();
            if (!excluded.contains(folderId) && cardFullyInsideGrid(card, m_grid)) {
                ids.append(folderId);
            }
        }
        return ids;
    }

    bool clickCardByFolderId(const QString &folderId, QString &titleOut) {
        QQuickItem *card = visibleCardByFolderId(folderId);
        if (card == nullptr) {
            return false;
        }
        titleOut = card->property("title").toString();
        if (!titleOut.isEmpty() && !m_sidebarTitles.contains(titleOut)) {
            m_sidebarTitles.append(titleOut);
        }
        const QPointF centre = card->mapToScene(QPointF(card->width() / 2.0, card->height() / 2.0));
        QTest::mouseClick(m_window, Qt::LeftButton, Qt::NoModifier, centre.toPoint());
        return true;
    }

    int runSidebarFade() {
        if (!waitForHome()) {
            return finish("sidebar-fade", false, QStringLiteral("setup=home-not-ready"), {});
        }
        const QList<QQuickItem *> firstCards = visibleCards(m_grid);
        if (firstCards.size() < 5) {
            return finish("sidebar-fade", false, QStringLiteral("setup=too-few-cards n=%1").arg(firstCards.size()), {});
        }
        QStringList folderIds;
        for (QQuickItem *card : firstCards) {
            if (cardFullyInsideGrid(card, m_grid)) {
                folderIds.append(card->property("folderId").toString());
            }
            const QString cardTitle = card->property("title").toString();
            if (!cardTitle.isEmpty() && !m_sidebarTitles.contains(cardTitle)) {
                m_sidebarTitles.append(cardTitle);
            }
        }
        if (folderIds.isEmpty()) {
            return finish("sidebar-fade", false, QStringLiteral("setup=no-full-card"), {});
        }
        QString clickedTitle;
        if (!clickCardByFolderId(folderIds.at(0), clickedTitle)) {
            return finish("sidebar-fade", false, QStringLiteral("setup=no-first-card"), {});
        }
        if (!waitFor([this] { return sidebarSettledToNewTitle(QString()); }, kWaitTimeoutMs)) {
            return finish("sidebar-fade", false, QStringLiteral("setup=sidebar-not-ready"), {});
        }
        const QString titleA = sidebarTitleText();
        pumpBackend(kSettleMs);

        m_timeline = QJsonArray{};
        m_sidebarRecording = true;
        m_recordTimer.start();
        const QStringList secondPicks = fullyVisibleFolderIds({folderIds.at(0)});
        const QString secondFolderId = secondPicks.value(0);
        QString clickedTitleB;
        if (secondFolderId.isEmpty() || !clickCardByFolderId(secondFolderId, clickedTitleB)) {
            m_sidebarRecording = false;
            return finish("sidebar-fade", false, QStringLiteral("setup=no-second-card"), {});
        }
        int clickAttempt = 1;
        while (m_recordTimer.elapsed() < kSidebarFadeSampleMs) {
            pumpBackend(20);
            if (sidebarSettledToNewTitle(titleA)) {
                break;
            }
            if (clickAttempt < secondPicks.size() && m_recordTimer.elapsed() > clickAttempt * 400) {
                clickCardByFolderId(secondPicks.at(clickAttempt), clickedTitleB);
                ++clickAttempt;
            }
        }
        m_sidebarRecording = false;
        saveGrab(QStringLiteral("frame_after_b.png"));
        const QJsonArray firstSamples = m_timeline;
        const QString titleB = sidebarTitleText();
        const bool firstOk = !titleB.isEmpty() && titleB != titleA && sidebarSettled(titleB);

        QString titleC;
        QString titleD;
        QString clickedTitleE;
        const QStringList rapidPicks = fullyVisibleFolderIds({folderIds.at(0), secondFolderId});
        if (rapidPicks.size() < kSidebarRapidClickCount) {
            return finish("sidebar-fade", false,
                          QStringLiteral("setup=too-few-rapid-cards n=%1").arg(rapidPicks.size()), {});
        }
        m_timeline = QJsonArray{};
        m_sidebarRecording = true;
        m_recordTimer.start();
        const bool rapidClicked = clickCardByFolderId(rapidPicks.at(0), titleC);
        pumpBackend(kSidebarRapidClickGapMs);
        const bool rapidClickedD = rapidClicked && clickCardByFolderId(rapidPicks.at(1), titleD);
        pumpBackend(kSidebarRapidClickGapMs);
        const bool rapidClickedE = rapidClickedD && clickCardByFolderId(rapidPicks.at(2), clickedTitleE);
        const bool rapidSettled =
            rapidClickedE && waitFor([this, titleB] { return sidebarSettledToNewTitle(titleB); }, kWaitTimeoutMs);
        m_sidebarRecording = false;
        saveGrab(QStringLiteral("frame_rapid_final.png"));
        const QJsonArray rapidSamples = m_timeline;
        const QString titleE = sidebarTitleText();

        if (!ensureSidebarItems()) {
            return finish("sidebar-fade", false, QStringLiteral("setup=sidebar-items-lost"), {});
        }
        const double openWidth = m_sidebarShell->width();
        QQuickItem *closeButton = findItemByObjectName(m_sidebarShell, "sidebarCloseButton");
        if (closeButton == nullptr || openWidth <= kEpsilonPx) {
            return finish("sidebar-fade", false,
                          QStringLiteral("setup=no-close-button width=%1").arg(openWidth, 0, 'f', 1), {});
        }
        m_timeline = QJsonArray{};
        m_sidebarRecording = true;
        m_recordTimer.start();
        clickItemCentre(closeButton);
        while (m_recordTimer.elapsed() < kSidebarFadeSampleMs) {
            pumpBackend(20);
            if (m_sidebarShell->width() <= kEpsilonPx
                && m_sidebarShell->property("displayedContentKey").toString().isEmpty()) {
                break;
            }
        }
        m_sidebarRecording = false;
        saveGrab(QStringLiteral("frame_after_close.png"));
        const QJsonArray closeSamples = m_timeline;
        const bool closeSettled = m_sidebarShell->width() <= kEpsilonPx
                                  && m_sidebarShell->property("displayedContentKey").toString().isEmpty()
                                  && sidebarTitleText().isEmpty();
        int closeMidFrames = 0;
        for (const QJsonValue &value : closeSamples) {
            const QJsonObject entry = value.toObject();
            const double width = entry.value(QStringLiteral("width")).toDouble();
            if (width > kEpsilonPx && width < openWidth - kEpsilonPx
                && entry.value(QStringLiteral("title")).toString() == titleE
                && !entry.value(QStringLiteral("displayed")).toString().isEmpty()) {
                ++closeMidFrames;
            }
        }

        int outMidFrames = 0;
        int bWhileOutFrames = 0;
        int inMidFrames = 0;
        for (const QJsonValue &value : firstSamples) {
            const QJsonObject entry = value.toObject();
            const QString title = entry.value(QStringLiteral("title")).toString();
            const double opacity = entry.value(QStringLiteral("opacity")).toDouble();
            const QString phase = entry.value(QStringLiteral("phase")).toString();
            if (title == titleA && opacity > kOpacityEps && opacity < 1.0 - kOpacityEps
                && phase == QLatin1StringView("out")) {
                ++outMidFrames;
            }
            if (title == titleB && phase == QLatin1StringView("out")) {
                ++bWhileOutFrames;
            }
            if (title == titleB && opacity > kOpacityEps && opacity < 1.0 - kOpacityEps
                && phase == QLatin1StringView("in")) {
                ++inMidFrames;
            }
        }
        int staleFrames = 0;
        for (const QJsonValue &value : rapidSamples) {
            const QString title = value.toObject().value(QStringLiteral("title")).toString();
            if (!title.isEmpty() && title != titleB && title != titleE) {
                ++staleFrames;
            }
        }
        const bool pass = outMidFrames >= 3 && bWhileOutFrames == 0 && inMidFrames >= 3 && firstOk && rapidSettled
                          && staleFrames == 0 && titleE != titleB && closeMidFrames >= 3 && closeSettled;
        const QString numbers = QStringLiteral("titleA=%1 titleB=%2 frames=%3 outMid=%4 bWhileOut=%5 inMid=%6 "
                                               "rapidFrames=%7 stale=%8 rapidSettled=%9 finalOk=%10 closeFrames=%11 "
                                               "closeMid=%12 closeSettled=%13 openWidth=%14")
                                    .arg(titleA, titleB)
                                    .arg(firstSamples.size())
                                    .arg(outMidFrames)
                                    .arg(bWhileOutFrames)
                                    .arg(inMidFrames)
                                    .arg(rapidSamples.size())
                                    .arg(staleFrames)
                                    .arg(rapidSettled)
                                    .arg(firstOk)
                                    .arg(closeSamples.size())
                                    .arg(closeMidFrames)
                                    .arg(closeSettled)
                                    .arg(openWidth, 0, 'f', 1);
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("sidebar-fade"));
        report.insert(QStringLiteral("titleA"), titleA);
        report.insert(QStringLiteral("titleB"), titleB);
        report.insert(QStringLiteral("titleC"), titleC);
        report.insert(QStringLiteral("titleD"), titleD);
        report.insert(QStringLiteral("titleE"), titleE);
        report.insert(QStringLiteral("outMidFrames"), outMidFrames);
        report.insert(QStringLiteral("bWhileOutFrames"), bWhileOutFrames);
        report.insert(QStringLiteral("inMidFrames"), inMidFrames);
        report.insert(QStringLiteral("staleFrames"), staleFrames);
        report.insert(QStringLiteral("rapidSettled"), rapidSettled);
        report.insert(QStringLiteral("finalOk"), firstOk);
        report.insert(QStringLiteral("samples"), firstSamples);
        report.insert(QStringLiteral("rapidSamples"), rapidSamples);
        report.insert(QStringLiteral("closeSamples"), closeSamples);
        report.insert(QStringLiteral("closeMidFrames"), closeMidFrames);
        report.insert(QStringLiteral("closeSettled"), closeSettled);
        report.insert(QStringLiteral("openWidth"), openWidth);
        report.insert(QStringLiteral("pass"), pass);
        return finish("sidebar-fade", pass, numbers, report);
    }

    QQuickItem *findHomeView(bool listMode) {
        QList<QQuickItem *> views;
        const QLatin1String wanted =
            listMode ? QLatin1StringView("QQuickListView") : QLatin1StringView("QQuickGridView");
        collectItems(
            m_window->contentItem(),
            [wanted](QQuickItem *item) {
                return QString::fromLatin1(item->metaObject()->className()).startsWith(wanted) && chainVisible(item)
                       && item->width() > 0;
            },
            views);
        QQuickItem *best = nullptr;
        int bestCount = -1;
        for (QQuickItem *view : views) {
            const int count = cardsIn(view).size();
            if (count > bestCount) {
                best = view;
                bestCount = count;
            }
        }
        return best;
    }

    double maxCardEffectiveOpacity(QQuickItem *view, bool &present) {
        present = false;
        double best = 0.0;
        if (view == nullptr) {
            return 0.0;
        }
        for (QQuickItem *card : cardsIn(view)) {
            present = true;
            best = qMax(best, effectiveOpacity(card));
        }
        return best;
    }

    QQuickItem *findIconByName(const QString &name) {
        QList<QQuickItem *> found;
        collectItems(
            m_window->contentItem(),
            [&name](QQuickItem *item) { return item->property("name").toString() == name && effectivelyVisible(item); },
            found);
        return found.isEmpty() ? nullptr : found.constFirst();
    }

    struct ViewSwitchStats {
        int outFrames = 0;
        int inFrames = 0;
        int bothFullyVisible = 0;
        int emptyWithoutSpinner = 0;
        bool sawNew = false;
        double finalOpacity = 0.0;
        bool pass = false;
        QJsonArray samples;
    };

    ViewSwitchStats sampleViewSwitch(bool targetList) {
        ViewSwitchStats stats;
        QElapsedTimer sampleTimer;
        sampleTimer.start();
        while (sampleTimer.elapsed() < kWaitTimeoutMs) {
            pumpBackend(kViewSwitchSampleMs);
            bool oldPresent = false;
            bool newPresent = false;
            const double oldMax = maxCardEffectiveOpacity(findHomeView(!targetList), oldPresent);
            const double newMax = maxCardEffectiveOpacity(findHomeView(targetList), newPresent);
            const bool spinner = transitionSpinnerVisible(m_window->contentItem());
            if (newPresent) {
                stats.sawNew = true;
            }
            if (!stats.sawNew) {
                if (oldPresent && oldMax > kOpacityEps && oldMax < 1.0 - kOpacityEps) {
                    ++stats.outFrames;
                }
            } else if (newPresent && newMax > kOpacityEps && newMax < 1.0 - kOpacityEps) {
                ++stats.inFrames;
            }
            stats.finalOpacity = newMax;
            if (oldPresent && newPresent && oldMax > 1.0 - kOpacityEps && newMax > 1.0 - kOpacityEps) {
                ++stats.bothFullyVisible;
            }
            if ((!oldPresent || oldMax <= kOpacityEps) && (!newPresent || newMax <= kOpacityEps) && !spinner) {
                ++stats.emptyWithoutSpinner;
            }
            stats.samples.append(QJsonObject{{QStringLiteral("t_ms"), static_cast<double>(sampleTimer.elapsed())},
                                             {QStringLiteral("old"), oldMax},
                                             {QStringLiteral("new"), newMax},
                                             {QStringLiteral("spinner"), spinner}});
            if (stats.sawNew && newMax > 1.0 - kOpacityEps && stats.inFrames >= 3) {
                break;
            }
        }
        stats.pass = stats.outFrames >= 3 && stats.inFrames >= 3 && stats.bothFullyVisible == 0
                     && stats.emptyWithoutSpinner == 0 && stats.sawNew && stats.finalOpacity > 1.0 - kOpacityEps;
        return stats;
    }

    static QString viewSwitchNumbers(const QString &prefix, const ViewSwitchStats &stats) {
        return QStringLiteral(
                   "%1 outFrames=%2 inFrames=%3 bothFully=%4 emptyNoSpinner=%5 sawNew=%6 finalOpacity=%7 pass=%8")
            .arg(prefix)
            .arg(stats.outFrames)
            .arg(stats.inFrames)
            .arg(stats.bothFullyVisible)
            .arg(stats.emptyWithoutSpinner)
            .arg(stats.sawNew)
            .arg(stats.finalOpacity, 0, 'f', 3)
            .arg(stats.pass);
    }

    bool samplePixel(QQuickItem *item, const QPointF &itemPoint, double &luminance, int &maxChannel) {
        luminance = 0.0;
        maxChannel = 0;
        if (item == nullptr || m_grabbing) {
            return false;
        }
        const QPoint point = item->mapToScene(itemPoint).toPoint();
        m_grabbing = true;
        const QImage frame = m_window->grabWindow();
        m_grabbing = false;
        if (!frame.rect().contains(point)) {
            return false;
        }
        const QColor color = frame.pixelColor(point);
        luminance = (0.2126 * color.red() + 0.7152 * color.green() + 0.0722 * color.blue()) / 255.0;
        maxChannel = qMax(qMax(color.red(), color.green()), color.blue());
        return true;
    }

    bool checkLocalListRow(double &previewOpacity, int &previewStatus, int &previewMaxChannel, bool &badText) {
        previewOpacity = 0.0;
        previewStatus = -1;
        previewMaxChannel = 0;
        badText = false;
        QQuickItem *view = findHomeView(true);
        if (view == nullptr) {
            return false;
        }
        const QList<QQuickItem *> cards = visibleCards(view);
        if (cards.isEmpty()) {
            return false;
        }
        QQuickItem *card = cards.constFirst();
        QQuickItem *preview = findPreview(card);
        if (preview == nullptr) {
            return false;
        }
        previewStatus = preview->property("status").toInt();
        previewOpacity = effectiveOpacity(preview);
        double luminance = 0.0;
        samplePixel(preview, QPointF(preview->width() / 2.0, preview->height() / 2.0), luminance, previewMaxChannel);
        QList<QQuickItem *> texts;
        collectItems(
            card,
            [](QQuickItem *item) {
                return isTextItem(item) && effectivelyVisible(item)
                       && !item->property("text").toString().trimmed().isEmpty();
            },
            texts);
        for (QQuickItem *text : texts) {
            const QString value = text->property("text").toString().trimmed();
            if (value == QLatin1StringView("Unknown") || value == QLatin1StringView("0")) {
                badText = true;
            }
        }
        return previewStatus == 1 && previewOpacity > 0.99 && previewMaxChannel > 90 && !badText;
    }

    int runViewSwitch() {
        if (!waitForHome()) {
            return finish("viewswitch", false, QStringLiteral("setup=home-not-ready"), {});
        }
        QQuickItem *listIcon = findIconByName(QStringLiteral("view_list"));
        if (listIcon == nullptr) {
            return finish("viewswitch", false, QStringLiteral("setup=list-toggle-not-found"), {});
        }
        clickItemCentre(listIcon);
        const ViewSwitchStats toList = sampleViewSwitch(true);
        pumpBackend(1500);
        double previewOpacity = 0.0;
        int previewStatus = -1;
        int previewMaxChannel = 0;
        bool badText = false;
        const bool localOk = checkLocalListRow(previewOpacity, previewStatus, previewMaxChannel, badText);
        QQuickItem *gridIcon = findIconByName(QStringLiteral("grid_view"));
        if (gridIcon == nullptr) {
            return finish("viewswitch", false,
                          QStringLiteral("setup=grid-toggle-not-found %1 localOk=%2")
                              .arg(viewSwitchNumbers(QStringLiteral("toList"), toList))
                              .arg(localOk),
                          {});
        }
        clickItemCentre(gridIcon);
        const ViewSwitchStats toGrid = sampleViewSwitch(false);
        saveGrab(QStringLiteral("frame_final.png"));
        const bool pass = toList.pass && toGrid.pass && localOk;
        const QString numbers =
            QStringLiteral("%1 | %2 | local previewOpacity=%3 status=%4 maxChannel=%5 badText=%6 localOk=%7")
                .arg(viewSwitchNumbers(QStringLiteral("toList"), toList))
                .arg(viewSwitchNumbers(QStringLiteral("toGrid"), toGrid))
                .arg(previewOpacity, 0, 'f', 3)
                .arg(previewStatus)
                .arg(previewMaxChannel)
                .arg(badText)
                .arg(localOk);
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("viewswitch"));
        report.insert(QStringLiteral("toList"),
                      QJsonObject{{QStringLiteral("samples"), toList.samples}, {QStringLiteral("pass"), toList.pass}});
        report.insert(QStringLiteral("toGrid"),
                      QJsonObject{{QStringLiteral("samples"), toGrid.samples}, {QStringLiteral("pass"), toGrid.pass}});
        report.insert(QStringLiteral("previewOpacity"), previewOpacity);
        report.insert(QStringLiteral("previewStatus"), previewStatus);
        report.insert(QStringLiteral("previewMaxChannel"), previewMaxChannel);
        report.insert(QStringLiteral("badText"), badText);
        report.insert(QStringLiteral("localOk"), localOk);
        report.insert(QStringLiteral("pass"), pass);
        return finish("viewswitch", pass, numbers, report);
    }

    static double colorEffectiveLuminance(QQuickItem *item, bool &valid) {
        valid = false;
        if (item == nullptr) {
            return 0.0;
        }
        const QVariant value = item->property("color");
        if (!value.isValid() || value.canConvert<QColor>() == false) {
            return 0.0;
        }
        const QColor color = value.value<QColor>();
        if (!color.isValid()) {
            return 0.0;
        }
        valid = true;
        const double lum = 0.2126 * color.redF() + 0.7152 * color.greenF() + 0.0722 * color.blueF();
        return lum * color.alphaF();
    }

    struct HoverStats {
        bool pass = false;
        bool hasColor = false;
        double hoveredPixel = 0.0;
        double normalPixel = 0.0;
        double maxPixel = 0.0;
        double hoveredColor = 0.0;
        double normalColor = 0.0;
        double maxColor = 0.0;
        int samples = 0;
    };

    HoverStats sampleHoverLeave(QQuickItem *card, double bgPointY) {
        HoverStats stats;
        const QPointF centre = card->mapToScene(QPointF(card->width() / 2.0, card->height() / 2.0));
        QTest::mouseMove(m_window, centre.toPoint());
        pumpBackend(kHoverSettleMs);
        double luminance = 0.0;
        int maxChannel = 0;
        const QPointF bgPoint(card->width() / 2.0, bgPointY);
        samplePixel(card, bgPoint, luminance, maxChannel);
        stats.hoveredPixel = luminance;
        stats.maxPixel = luminance;
        stats.hoveredColor = colorEffectiveLuminance(card, stats.hasColor);
        stats.maxColor = stats.hoveredColor;
        QTest::mouseMove(m_window, QPoint(20, 20));
        QElapsedTimer sampleTimer;
        sampleTimer.start();
        while (sampleTimer.elapsed() < kHoverLeaveSampleMs) {
            pumpBackend(kViewSwitchSampleMs);
            samplePixel(card, bgPoint, luminance, maxChannel);
            stats.maxPixel = qMax(stats.maxPixel, luminance);
            bool colorValid = false;
            const double colorLum = colorEffectiveLuminance(card, colorValid);
            if (colorValid) {
                stats.hasColor = true;
                stats.maxColor = qMax(stats.maxColor, colorLum);
            }
            ++stats.samples;
        }
        pumpBackend(600);
        samplePixel(card, bgPoint, luminance, maxChannel);
        stats.normalPixel = luminance;
        stats.normalColor = colorEffectiveLuminance(card, stats.hasColor);
        const double pixelLimit = qMax(stats.hoveredPixel, stats.normalPixel) * 1.01 + kHoverLuminanceSlack;
        bool pixelOk = stats.maxPixel <= pixelLimit;
        bool colorOk = true;
        if (stats.hasColor) {
            const double colorLimit = qMax(stats.hoveredColor, stats.normalColor) * 1.01 + kHoverLuminanceSlack;
            colorOk = stats.maxColor <= colorLimit;
        }
        stats.pass = pixelOk && colorOk && stats.samples >= 10;
        return stats;
    }

    int runHoverFlash() {
        if (!waitForHome()) {
            return finish("hoverflash", false, QStringLiteral("setup=home-not-ready"), {});
        }
        pumpBackend(kSettleMs);
        const QList<QQuickItem *> gridCards = visibleCards(m_grid);
        if (gridCards.isEmpty()) {
            return finish("hoverflash", false, QStringLiteral("setup=no-grid-card"), {});
        }
        // Grid face background is only visible in the 3px border strip above the preview image.
        const HoverStats gridStats = sampleHoverLeave(gridCards.constFirst(), 1);
        QQuickItem *listIcon = findIconByName(QStringLiteral("view_list"));
        if (listIcon == nullptr) {
            return finish("hoverflash", false, QStringLiteral("setup=list-toggle-not-found"), {});
        }
        clickItemCentre(listIcon);
        pumpBackend(1500);
        QQuickItem *listView = findHomeView(true);
        if (listView == nullptr) {
            return finish("hoverflash", false, QStringLiteral("setup=no-list-view"), {});
        }
        const QList<QQuickItem *> listCards = visibleCards(listView);
        if (listCards.isEmpty()) {
            return finish("hoverflash", false, QStringLiteral("setup=no-list-card"), {});
        }
        const HoverStats listStats = sampleHoverLeave(listCards.constFirst(), 6);
        saveGrab(QStringLiteral("frame_final.png"));
        const bool pass = gridStats.pass && listStats.pass;
        const QString numbers =
            QStringLiteral("grid pixel hovered=%1 normal=%2 max=%3 pass=%4 samples=%5 | list pixel hovered=%6 "
                           "normal=%7 max=%8 color hovered=%9 normal=%10 max=%11 pass=%12 samples=%13")
                .arg(gridStats.hoveredPixel, 0, 'f', 3)
                .arg(gridStats.normalPixel, 0, 'f', 3)
                .arg(gridStats.maxPixel, 0, 'f', 3)
                .arg(gridStats.pass)
                .arg(gridStats.samples)
                .arg(listStats.hoveredPixel, 0, 'f', 3)
                .arg(listStats.normalPixel, 0, 'f', 3)
                .arg(listStats.maxPixel, 0, 'f', 3)
                .arg(listStats.hoveredColor, 0, 'f', 3)
                .arg(listStats.normalColor, 0, 'f', 3)
                .arg(listStats.maxColor, 0, 'f', 3)
                .arg(listStats.pass)
                .arg(listStats.samples);
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("hoverflash"));
        report.insert(QStringLiteral("gridPass"), gridStats.pass);
        report.insert(QStringLiteral("listPass"), listStats.pass);
        report.insert(QStringLiteral("gridHoveredPixel"), gridStats.hoveredPixel);
        report.insert(QStringLiteral("gridNormalPixel"), gridStats.normalPixel);
        report.insert(QStringLiteral("gridMaxPixel"), gridStats.maxPixel);
        report.insert(QStringLiteral("listHoveredPixel"), listStats.hoveredPixel);
        report.insert(QStringLiteral("listNormalPixel"), listStats.normalPixel);
        report.insert(QStringLiteral("listMaxPixel"), listStats.maxPixel);
        report.insert(QStringLiteral("listHoveredColor"), listStats.hoveredColor);
        report.insert(QStringLiteral("listNormalColor"), listStats.normalColor);
        report.insert(QStringLiteral("listMaxColor"), listStats.maxColor);
        report.insert(QStringLiteral("pass"), pass);
        return finish("hoverflash", pass, numbers, report);
    }

    QObject *findContextMenu() {
        // Popups are not visual children until opened, so walk QObject children as well as items.
        QList<QObject *> stack{m_window};
        QSet<QObject *> visited;
        while (!stack.isEmpty()) {
            QObject *object = stack.takeLast();
            if (object == nullptr || visited.contains(object)) {
                continue;
            }
            visited.insert(object);
            if (object->metaObject()->indexOfProperty("activeSubmenu") >= 0) {
                return object;
            }
            for (QObject *child : object->children()) {
                stack.append(child);
            }
            if (auto *item = qobject_cast<QQuickItem *>(object)) {
                for (QQuickItem *child : item->childItems()) {
                    stack.append(child);
                }
            }
        }
        return nullptr;
    }

    int runContextMenu() {
        if (!waitForHome()) {
            return finish("contextmenu", false, QStringLiteral("setup=home-not-ready"), {});
        }
        const QList<QQuickItem *> cards = visibleCards(m_grid);
        if (cards.isEmpty()) {
            return finish("contextmenu", false, QStringLiteral("setup=no-visible-card"), {});
        }
        m_contextMenu = findContextMenu();
        const QPointF centre = cards.constFirst()->mapToScene(
            QPointF(cards.constFirst()->width() / 2.0, cards.constFirst()->height() / 2.0));
        m_timeline = QJsonArray{};
        m_menuRecording = true;
        m_frameSaveCount = 0;
        m_lastFrameSaveMs = -kFrameSaveIntervalMs;
        m_recordTimer.start();
        QTest::mouseClick(m_window, Qt::RightButton, Qt::NoModifier, centre.toPoint());
        while (m_recordTimer.elapsed() < kContextMenuSampleMs) {
            pumpBackend(20);
        }
        m_menuRecording = false;
        saveGrab(QStringLiteral("frame_final.png"));
        if (m_contextMenu == nullptr) {
            m_contextMenu = findContextMenu();
        }

        int openedFrames = 0;
        int visibleFrames = 0;
        int changingFrames = 0;
        double lastOpacity = -1;
        double lastScale = -1;
        for (const QJsonValue &value : m_timeline) {
            const QJsonObject entry = value.toObject();
            if (entry.value(QStringLiteral("opened")).toBool()) {
                ++openedFrames;
            }
            // Popup.opened stays false until the enter transition finishes, so the changing entering frames are
            // visible-but-not-yet-opened.
            if (!entry.value(QStringLiteral("visible")).toBool()) {
                continue;
            }
            ++visibleFrames;
            const double opacity = entry.value(QStringLiteral("opacity")).toDouble();
            const double scale = entry.value(QStringLiteral("scale")).toDouble();
            if (qAbs(opacity - lastOpacity) > boundEps() || qAbs(scale - lastScale) > boundEps()) {
                ++changingFrames;
                lastOpacity = opacity;
                lastScale = scale;
            }
        }
        bool finalOk = false;
        double finalOpacity = 0;
        double finalScale = 0;
        QRectF menuRect;
        if (m_contextMenu != nullptr) {
            finalOpacity = m_contextMenu->property("opacity").toDouble();
            finalScale = m_contextMenu->property("scale").toDouble();
            double menuWidth = m_contextMenu->property("width").toDouble();
            double menuHeight = m_contextMenu->property("height").toDouble();
            menuWidth = qMax(menuWidth, m_contextMenu->property("contentWidth").toDouble());
            menuHeight = qMax(menuHeight, m_contextMenu->property("contentHeight").toDouble());
            if (auto *content = qvariant_cast<QQuickItem *>(m_contextMenu->property("contentItem"))) {
                menuWidth = qMax(menuWidth, content->width());
                menuHeight = qMax(menuHeight, content->height());
            }
            menuRect = QRectF(m_contextMenu->property("x").toDouble(), m_contextMenu->property("y").toDouble(),
                              menuWidth, menuHeight);
            if (menuRect.width() <= 0 || menuRect.height() <= 0) {
                QList<QQuickItem *> candidates;
                collectItems(
                    m_window->contentItem(),
                    [this](QQuickItem *item) {
                        return effectivelyVisible(item) && item->width() > 100 && item->height() > 50;
                    },
                    candidates);
                for (QQuickItem *candidate : candidates) {
                    const QRectF rect = candidate->mapRectToScene(candidate->boundingRect()).normalized();
                    if (qAbs(rect.left() - menuRect.left()) <= 1.0 && qAbs(rect.top() - menuRect.top()) <= 1.0
                        && rect.width() > menuRect.width()) {
                        menuRect = rect;
                    }
                }
            }
            const QRectF windowRect(QPointF(0, 0), QSizeF(m_window->width(), m_window->height()));
            finalOk = m_contextMenu->property("opened").toBool() && m_contextMenu->property("visible").toBool()
                      && finalOpacity >= 0.99 && finalScale >= 0.99 && windowRect.contains(menuRect);
        }
        const bool pass = changingFrames >= 3 && finalOk;
        const QString numbers =
            QStringLiteral("centre=(%1,%2) frames=%3 openedFrames=%4 visibleFrames=%5 changingFrames=%6 "
                           "finalOpacity=%7 finalScale=%8 menuRect=(%9,%10,%11,%12) window=%13x%14 finalOk=%15")
                .arg(centre.x(), 0, 'f', 1)
                .arg(centre.y(), 0, 'f', 1)
                .arg(m_timeline.size())
                .arg(openedFrames)
                .arg(visibleFrames)
                .arg(changingFrames)
                .arg(finalOpacity, 0, 'f', 3)
                .arg(finalScale, 0, 'f', 3)
                .arg(menuRect.x(), 0, 'f', 1)
                .arg(menuRect.y(), 0, 'f', 1)
                .arg(menuRect.width(), 0, 'f', 1)
                .arg(menuRect.height(), 0, 'f', 1)
                .arg(m_window->width())
                .arg(m_window->height())
                .arg(finalOk);
        QJsonObject report;
        report.insert(QStringLiteral("scenario"), QStringLiteral("contextmenu"));
        report.insert(QStringLiteral("centreX"), centre.x());
        report.insert(QStringLiteral("centreY"), centre.y());
        report.insert(QStringLiteral("openedFrames"), openedFrames);
        report.insert(QStringLiteral("visibleFrames"), visibleFrames);
        report.insert(QStringLiteral("changingFrames"), changingFrames);
        report.insert(QStringLiteral("finalOpacity"), finalOpacity);
        report.insert(QStringLiteral("finalScale"), finalScale);
        report.insert(QStringLiteral("menuX"), menuRect.x());
        report.insert(QStringLiteral("menuY"), menuRect.y());
        report.insert(QStringLiteral("menuWidth"), menuRect.width());
        report.insert(QStringLiteral("menuHeight"), menuRect.height());
        report.insert(QStringLiteral("finalOk"), finalOk);
        report.insert(QStringLiteral("pass"), pass);
        report.insert(QStringLiteral("samples"), m_timeline);
        return finish("contextmenu", pass, numbers, report);
    }

    static double boundEps() { return 0.001; }

    QString m_scenario;
    QString m_outDir;
    QString m_fixtureDir;
    double m_scrollSpeed;
    int m_notches;
    int m_gifFrameMs;
    int m_steamDelayMs = 0;
    QTemporaryDir m_gifDir;
    QJsonObject m_wallpaperPayload;
    FakeBackend m_backend;
    QTemporaryDir m_settingsDir;
    std::unique_ptr<AppServices> m_services;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    QQuickWindow *m_window = nullptr;
    std::unique_ptr<QPointingDevice> m_wheelDevice;
    QElapsedTimer m_clock;
    QElapsedTimer m_recordTimer;
    QJsonArray m_timeline;
    QQuickItem *m_grid = nullptr;
    bool m_wheelRecording = false;
    bool m_menuRecording = false;
    bool m_resumeRecording = false;
    bool m_sidebarRecording = false;
    QQuickItem *m_sidebarShell = nullptr;
    QQuickItem *m_sidebarBody = nullptr;
    QQuickItem *m_sidebarSwap = nullptr;
    QStringList m_sidebarTitles;
    bool m_grabbing = false;
    bool m_frameDirty = false;
    int m_frameSaveCount = 0;
    qint64 m_lastFrameSaveMs = 0;
    QObject *m_contextMenu = nullptr;
    delayed_image_server::DelayedImageServer m_shimmerServer{delayed_image_server::solidPngBytes(Qt::darkCyan),
                                                             kShimmerReplyMs};
    QString m_resumeFolderId;
    QString m_resumePhase = QStringLiteral("pre");
    bool m_resumeSettled = false;
    qint64 m_lastResumeGrabMs = -kFrameSaveIntervalMs;
    int m_resumeSeenFrame = -1;
    int m_preCullFrame = -1;
    int m_resumeFrame = -1;
    QImage m_preCullGrab;
    QImage m_resumeGrab;
    QJsonArray m_reentrySamples;
    bool m_reentryStarted = false;
    double m_reentryFirstOpacity = -1.0;
    bool m_workshopFrameRecording = false;
    bool m_recordingListMode = false;
    QPointer<QQuickItem> m_recordingView;
    QElapsedTimer m_workshopRecordTimer;
    QSet<QString> m_preExistingIds;
    QSet<QString> m_newCardSeen;
    QMap<QString, double> m_newCardMaxOpacity;
    QMap<QString, double> m_newCardMaxScale;
    QJsonArray m_workshopFrames;
    int m_firstFrameFlashes = 0;
    int m_firstFrameScaleFlashes = 0;
    int m_opacityDecreases = 0;
    int m_scaleDecreases = 0;
};

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    qputenv("QT_QUICK_BACKEND", "rhi");
    qputenv("QSG_RHI_BACKEND", "opengl");
    QGuiApplication app(argc, argv);
    if (argc < 2) {
        std::printf("usage: app-probe "
                    "<wheel|resume|workshop|workshopgif|workshoppage|workshoppage-slow|workshopfirst|contextmenu|"
                    "shimmer|sidebar-fade|viewswitch|hoverflash> [scrollSpeed] [notches] [--out=dir]\n");
        return 2;
    }
    const QString scenario = QString::fromLocal8Bit(argv[1]);
    double scrollSpeed = kDefaultScrollSpeed;
    int notches = kDefaultNotches;
    QString outDir = QStringLiteral("build/probe/%1").arg(scenario);
    int positional = 0;
    for (int i = 2; i < argc; ++i) {
        const QString arg = QString::fromLocal8Bit(argv[i]);
        if (arg.startsWith(QLatin1StringView("--out="))) {
            outDir = arg.mid(6);
        } else if (positional == 0) {
            scrollSpeed = qBound(kScrollSpeedMin, arg.toDouble(), kScrollSpeedMax);
            ++positional;
        } else if (positional == 1) {
            notches = arg.toInt();
            ++positional;
        }
    }
    QString fixtureDir = qEnvironmentVariable("LWPE_GUI_PROBE_FIXTURES");
#ifdef LWPE_GUI_PROBE_FIXTURE_DIR
    if (fixtureDir.isEmpty()) {
        fixtureDir = QString::fromLatin1(LWPE_GUI_PROBE_FIXTURE_DIR);
    }
#endif
    if (fixtureDir.isEmpty()) {
        fixtureDir = QStringLiteral("src/frontend/tests/probe/fixtures");
    }
    QCoreApplication::setOrganizationName(QStringLiteral("lwpe-gui-probe-tests"));
    QCoreApplication::setApplicationName(QStringLiteral("lwpe-gui-probe-tests"));
    QSettings::setDefaultFormat(QSettings::IniFormat);
    const int gifFrameMs = scenario == QLatin1StringView("resume") ? kResumeFrameMs : kGifFrameMs;
    const bool slowSteam =
        scenario == QLatin1StringView("workshoppage-slow") || scenario == QLatin1StringView("workshopfirst");
    const int steamDelayMs = slowSteam ? kSlowSteamDelayMs : 0;
    Probe probe(scenario, outDir, fixtureDir, scrollSpeed, notches, gifFrameMs, steamDelayMs);
    return probe.run();
}
