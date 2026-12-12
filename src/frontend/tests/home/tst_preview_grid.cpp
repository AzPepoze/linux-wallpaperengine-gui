#include "home_fixture.h"
#include "preview_player.h"

#include <QColor>
#include <QFile>
#include <QImage>
#include <QJsonArray>
#include <QJsonObject>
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
constexpr int kGifCount = 160;
// Newest first in the Home grid, so the GIF cards are the ones on screen at the top.
constexpr int kGifDateBase = 1800000000;
constexpr int kPlainDateBase = 1700000000;
constexpr int kFrameSizePx = 64;
constexpr int kWaitMs = 5000;
// 32x32 gradient GIF: 3 frames, 100 ms each, looping.
constexpr char kGradientGifBase64[] =
    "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"
    "pZpu2imooS76aqmyolrrqrgGBAA7";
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

bool writeGif(const QString &path) {
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }
    const QByteArray bytes = QByteArray::fromBase64(kGradientGifBase64);
    return file.write(bytes) == bytes.size();
}

// Replay shape: most entries preview an animated GIF; the rest only have a plain preview.
QJsonObject wallpapersFor(const QString &dir) {
    const QString preview = dir + QStringLiteral("/preview.png");
    const bool previewOk = gradientImage(1).save(preview, "PNG");
    const QString gif = dir + QStringLiteral("/animated.gif");
    const bool gifOk = writeGif(gif);
    Q_ASSERT(previewOk && gifOk);
    QJsonObject wallpapers;
    for (int i = 0; i < kCardCount; ++i) {
        const QString previewPath = i < kGifCount ? gif : preview;
        QJsonObject entry{
            {QStringLiteral("previewPath"), QStringLiteral("wallpaper://") + previewPath},
            {QStringLiteral("folderPath"), QStringLiteral("/canned/%1").arg(i)},
            {QStringLiteral("installDate"), (i < kGifCount ? kGifDateBase : kPlainDateBase) + i},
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
