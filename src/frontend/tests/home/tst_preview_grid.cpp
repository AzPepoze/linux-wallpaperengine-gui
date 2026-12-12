#include "home_fixture.h"
#include "preview_player.h"

#include <QColor>
#include <QImage>
#include <QJsonArray>
#include <QJsonObject>
#include <QPainter>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSet>
#include <QTemporaryDir>
#include <QTest>
#include "../test_main.h"

#include <algorithm>

// ============================
// Config
// ============================

namespace {

constexpr int kCardCount = 196;
constexpr int kStrippedCount = 160;
// Newest first in the Home grid, so the strip cards are the ones on screen at the top.
constexpr int kStrippedDateBase = 1800000000;
constexpr int kPlainDateBase = 1700000000;
constexpr int kFrameSizePx = 64;
constexpr int kStripFrames = 3;
constexpr int kStripFrameMs = 100;
constexpr int kWaitMs = 5000;
constexpr int kSettleMs = 500;
constexpr int kScrollTargetY = 3000;
constexpr int kSampleGrid = 3;
constexpr int kMinDistinctColors = 3;
constexpr int kCardInsetPx = 4;

const QString kHomeHostQml = QStringLiteral(R"(
import QtQuick
import QtQuick.Window
import LwpeGui.Features.Home

Window {
    width: 1200
    height: 800
    visible: true
    HomeView {
        i18n: ctxI18n
        settings: ctxSettings
        wallpapers: ctxWallpapers
        library: ctxLibrary
        screens: ctxScreens
        playlists: ctxPlaylists
        themes: ctxThemes
        markup: ctxMarkup
        properties: ctxProps
    }
}
)");

} // namespace

// ============================
// Helpers
// ============================

namespace {

// Gradient frames, so a frame that renders as one flat colour is detectable.
QImage gradientImage(int seed) {
    QImage image(kFrameSizePx, kFrameSizePx, QImage::Format_ARGB32);
    for (int y = 0; y < kFrameSizePx; ++y) {
        for (int x = 0; x < kFrameSizePx; ++x) {
            image.setPixelColor(x, y, QColor(x * 255 / kFrameSizePx, y * 255 / kFrameSizePx, (seed * 80) % 256));
        }
    }
    return image;
}

QImage stripImage() {
    QImage strip(kFrameSizePx * kStripFrames, kFrameSizePx, QImage::Format_ARGB32);
    QPainter painter(&strip);
    for (int frame = 0; frame < kStripFrames; ++frame) {
        painter.drawImage(frame * kFrameSizePx, 0, gradientImage(frame));
    }
    return strip;
}

QString writePng(const QString &path, const QImage &image) {
    return image.save(path, "PNG") ? path : QString();
}

// Replay shape: most entries have thumb, poster and strip; the rest only have a plain preview.
QJsonObject wallpapersFor(const QString &dir) {
    const QString poster = writePng(dir + QStringLiteral("/poster.png"), gradientImage(0));
    const QString stripPath = writePng(dir + QStringLiteral("/strip.png"), stripImage());
    const QString preview = writePng(dir + QStringLiteral("/preview.png"), gradientImage(1));
    QJsonObject wallpapers;
    for (int i = 0; i < kCardCount; ++i) {
        QJsonObject entry{
            {QStringLiteral("previewPath"), QStringLiteral("wallpaper://") + preview},
            {QStringLiteral("folderPath"), QStringLiteral("/canned/%1").arg(i)},
            {QStringLiteral("installDate"), (i < kStrippedCount ? kStrippedDateBase : kPlainDateBase) + i},
            {QStringLiteral("projectData"),
             QJsonObject{
                 {QStringLiteral("title"), QStringLiteral("Title %1").arg(i)},
                 {QStringLiteral("type"), QStringLiteral("Scene")},
                 {QStringLiteral("tags"), QJsonArray{}},
                 {QStringLiteral("contentrating"), QStringLiteral("everyone")},
                 {QStringLiteral("approved"), false},
                 {QStringLiteral("workshopid"), QString()},
             }},
        };
        if (i < kStrippedCount) {
            entry.insert(QStringLiteral("thumbPath"), QStringLiteral("wallpaper://") + poster);
            entry.insert(QStringLiteral("posterPath"), QStringLiteral("wallpaper://") + poster);
            entry.insert(QStringLiteral("stripPath"), QStringLiteral("wallpaper://") + stripPath);
            entry.insert(QStringLiteral("stripFrameWidth"), kFrameSizePx);
            entry.insert(QStringLiteral("stripFrameHeight"), kFrameSizePx);
            entry.insert(QStringLiteral("stripCols"), kStripFrames);
            entry.insert(QStringLiteral("stripFrameCount"), kStripFrames);
            entry.insert(QStringLiteral("stripFrameDurationMs"), kStripFrameMs);
            entry.insert(QStringLiteral("stripLoopCount"), 0);
        }
        wallpapers.insert(QStringLiteral("id%1").arg(i), entry);
    }
    return wallpapers;
}

void collectCards(QQuickItem *item, QList<QQuickItem *> &cards) {
    if (item->property("folderId").isValid() && item->property("imageReady").isValid()) {
        cards.append(item);
    }
    for (QQuickItem *child : item->childItems()) {
        collectCards(child, cards);
    }
}

QList<QQuickItem *> cardsIn(QQuickItem *root) {
    QList<QQuickItem *> cards;
    collectCards(root, cards);
    return cards;
}

void collectGrids(QQuickItem *item, QList<QQuickItem *> &grids) {
    if (QString::fromLatin1(item->metaObject()->className()).startsWith(QLatin1StringView("QQuickGridView"))) {
        grids.append(item);
    }
    for (QQuickItem *child : item->childItems()) {
        collectGrids(child, grids);
    }
}

// The card grid is the GridView holding the most cards.
QQuickItem *findCardGrid(QQuickItem *root) {
    QList<QQuickItem *> grids;
    collectGrids(root, grids);
    QQuickItem *best = nullptr;
    int bestCards = -1;
    for (QQuickItem *grid : grids) {
        const int count = cardsIn(grid).size();
        if (count > bestCards) {
            best = grid;
            bestCards = count;
        }
    }
    return best;
}

bool intersectsViewport(QQuickItem *card, QQuickItem *grid) {
    const QRectF cardRect = card->mapRectToItem(grid, card->boundingRect()).normalized();
    return QRectF(QPointF(0, 0), grid->size()).intersects(cardRect);
}

int visibleCardCount(const QList<QQuickItem *> &cards, QQuickItem *grid) {
    return static_cast<int>(
        std::count_if(cards.begin(), cards.end(), [grid](QQuickItem *card) { return intersectsViewport(card, grid); }));
}

// Samples a grid of points inside the card on the window grab; a flat square has one colour.
int distinctColorsInCard(const QImage &shot, QQuickItem *card) {
    const QRectF rect =
        card->mapRectToScene(card->boundingRect()).adjusted(kCardInsetPx, kCardInsetPx, -kCardInsetPx, -kCardInsetPx);
    QSet<QRgb> colors;
    for (int row = 0; row < kSampleGrid; ++row) {
        for (int col = 0; col < kSampleGrid; ++col) {
            const int x = static_cast<int>(rect.left() + rect.width() * (col + 0.5) / kSampleGrid);
            const int y = static_cast<int>(rect.top() + rect.height() * (row + 0.5) / kSampleGrid);
            colors.insert(shot.pixel(x, y));
        }
    }
    return static_cast<int>(colors.size());
}

struct HomeScene {
    home_fixture::HomeFixture fixture;
    QQmlEngine engine;
    QObject *host = nullptr;
    QQuickWindow *window = nullptr;
};

bool buildHome(HomeScene &scene, const QJsonObject &wallpapers) {
    if (!scene.fixture.load(wallpapers)) {
        return false;
    }
    QQmlContext *context = scene.engine.rootContext();
    context->setContextProperty(QStringLiteral("ctxI18n"), scene.fixture.i18n());
    context->setContextProperty(QStringLiteral("ctxSettings"), scene.fixture.settings());
    context->setContextProperty(QStringLiteral("ctxWallpapers"), scene.fixture.wallpapers());
    context->setContextProperty(QStringLiteral("ctxLibrary"), scene.fixture.library());
    context->setContextProperty(QStringLiteral("ctxScreens"), scene.fixture.screens());
    context->setContextProperty(QStringLiteral("ctxPlaylists"), scene.fixture.playlists());
    context->setContextProperty(QStringLiteral("ctxThemes"), scene.fixture.themes());
    context->setContextProperty(QStringLiteral("ctxMarkup"), scene.fixture.markup());
    context->setContextProperty(QStringLiteral("ctxProps"), scene.fixture.properties());
    QQmlComponent component(&scene.engine);
    component.setData(kHomeHostQml.toUtf8(), QUrl());
    if (!component.isReady()) {
        return false;
    }
    scene.host = component.create();
    scene.window = qobject_cast<QQuickWindow *>(scene.host);
    return scene.window != nullptr;
}

} // namespace

// ============================
// Main logic
// ============================

class PreviewGridTest : public QObject {
    Q_OBJECT

  private slots:
    void playingCountTracksVisibleCards();
    void visibleCardsShowPreviews();
};

void PreviewGridTest::playingCountTracksVisibleCards() {
    QTemporaryDir root;
    QVERIFY(root.isValid());
    HomeScene scene;
    QVERIFY(buildHome(scene, wallpapersFor(root.path())));
    QQuickItem *content = scene.window->contentItem();
    QVERIFY(QTest::qWaitFor([content] { return !cardsIn(content).isEmpty(); }, kWaitMs));
    QQuickItem *grid = findCardGrid(content);
    QVERIFY(grid);
    QTest::qWait(kSettleMs);

    grid->setProperty("contentY", kScrollTargetY);
    QTest::qWait(kSettleMs);
    const int visible = visibleCardCount(cardsIn(grid), grid);
    const int playing = PreviewPlayer::instance()->playingCount();
    QVERIFY(visible > 0);
    QVERIFY2(playing <= visible,
             qPrintable(QStringLiteral("playingCount %1 > visible cells %2").arg(playing).arg(visible)));
    delete scene.host;
}

void PreviewGridTest::visibleCardsShowPreviews() {
    QTemporaryDir root;
    QVERIFY(root.isValid());
    HomeScene scene;
    QVERIFY(buildHome(scene, wallpapersFor(root.path())));
    QQuickItem *content = scene.window->contentItem();
    QVERIFY(QTest::qWaitFor([content] { return !cardsIn(content).isEmpty(); }, kWaitMs));
    QQuickItem *grid = findCardGrid(content);
    QVERIFY(grid);
    QVERIFY(QTest::qWaitFor(
        [grid] {
            const QList<QQuickItem *> cards = cardsIn(grid);
            return std::all_of(cards.begin(), cards.end(), [grid](QQuickItem *card) {
                return !intersectsViewport(card, grid) || card->property("imageReady").toBool();
            });
        },
        kWaitMs));
    QTest::qWait(kSettleMs);

    const QImage shot = scene.window->grabWindow();
    int checked = 0;
    for (QQuickItem *card : cardsIn(grid)) {
        if (!intersectsViewport(card, grid)) {
            continue;
        }
        ++checked;
        const int colors = distinctColorsInCard(shot, card);
        QVERIFY2(colors >= kMinDistinctColors, qPrintable(QStringLiteral("card %1 is a flat square (%2 colours)")
                                                              .arg(card->property("folderId").toString())
                                                              .arg(colors)));
    }
    QVERIFY(checked > 0);
    delete scene.host;
}

LWPE_GUI_REGISTER_TEST(PreviewGridTest)
#include "tst_preview_grid.moc"
