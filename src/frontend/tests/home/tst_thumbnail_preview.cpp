#include "home_fixture.h"

#include <QFile>
#include <QImage>
#include <QJsonArray>
#include <QJsonObject>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

constexpr char kFolderName[] = "1234567890";
constexpr char kDirName[] = "dir \xc3\xa9";
constexpr char kFileName[] = "x.gif";
constexpr char kRedGifBase64[] =
    "R0lGODdhqgCqAIEAAP8AAAAAAAAAAAAAACwAAAAAqgCqAEAI/"
    "wABCBxIsKDBgwgTKlzIsKHDhxAjSpxIsaLFixgzatzIsaPHjyBDihxJsqTJkyhTqlzJsqXLlzBjypxJs6bNmzhz6tzJs6fPn0CDCh1KtKjRo0iTKl3"
    "KtKnTp1CjSp1KtarVq1izat3KtavXr2DDih1LtqzZs2jTql3Ltq3bt3Djyp1Lt67du3jz6t3Lt6/"
    "fv4ADCx5MuLDhw4gTK17MuLHjx5AjS55MubLly5gza97MubPnz6BDix5NurTp06hTq17NurXr17Bjy55Nu7bt27hz697Nu7fv38CDCx9OvLjx48iTK"
    "1/OvLnz59CjS59Ovbr169iza9/Ovbv37+DDixIfT768+fPo06tfz769+/fcAwIAOw==";
// 2-frame 16x16 GIF looping forever: frame 1 solid red, frame 2 solid blue, 100ms each.
constexpr char kAnimatedGifBase64[] =
    "R0lGODlhEAAQAIAAAP8AAAAA/yH/"
    "C05FVFNDQVBFMi4wAwEAAAAh+QQECgAAACwAAAAAEAAQAAACDoSPqcvtD6OctNqLsz4FACH5BAQKAAAALAAAAAAQABAAAAIOjI+py+"
    "0Po5y02ouzPgUAOw==";
// 16x16 solid red poster PNG.
constexpr char kPosterPngBase64[] =
    "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAGUlEQVR4nGP4z8BAEiJN9aiG0VBiGEpJAwCQ+f8B0adKSwAAAABJRU5ErkJggg==";
// 32x16 strip PNG: two 16x16 frames side by side, first red, second blue.
constexpr char kStripPngBase64[] = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAQCAIAAAD4YuoOAAAAJElEQVR4nGP4z8BAEiJR+"
                                   "X9SlY9aMBpEo6loNB+MFhUMA5EPAFCm/hBy5cirAAAAAElFTkSuQmCC";
constexpr int kImageWaitMs = 5000;

const QString kCardHostQml = QStringLiteral(R"(
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import LwpeGui.Features.Wallpaper

Window {
    width: 400
    height: 400
    visible: true
    property var card: rep.count > 0 ? rep.itemAt(0) : null

    Repeater {
        id: rep
        model: ctxWallpapers
        delegate: WallpaperCard {}
    }
}
)");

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

QString writeGif(const QString &dir, const char *base64) {
    QFile file(dir + QLatin1Char('/') + QLatin1StringView(kFileName));
    if (!file.open(QIODevice::WriteOnly)) {
        return {};
    }
    file.write(QByteArray::fromBase64(base64));
    file.close();
    return file.fileName();
}

QString writeTinyGif(const QString &dir) {
    return writeGif(dir, kRedGifBase64);
}

QString writeAnimatedGif(const QString &dir) {
    return writeGif(dir, kAnimatedGifBase64);
}

QString writePng(const QString &dir, const char *name, const char *base64) {
    QFile file(dir + QLatin1Char('/') + QLatin1StringView(name));
    if (!file.open(QIODevice::WriteOnly)) {
        return {};
    }
    file.write(QByteArray::fromBase64(base64));
    file.close();
    return file.fileName();
}

QJsonObject thumbEntry(const QString &thumbPath, const QString &title) {
    return QJsonObject{
        {QStringLiteral("previewPath"), thumbPath},
        {QStringLiteral("thumbPath"), thumbPath},
        {QStringLiteral("folderPath"), QStringLiteral("/canned/") + title.toLower()},
        {QStringLiteral("installDate"), 1700000100},
        {QStringLiteral("projectData"),
         QJsonObject{
             {QStringLiteral("title"), title},
             {QStringLiteral("type"), QStringLiteral("Scene")},
             {QStringLiteral("tags"), QJsonArray{}},
             {QStringLiteral("contentrating"), QStringLiteral("everyone")},
             {QStringLiteral("approved"), false},
             {QStringLiteral("workshopid"), QStringLiteral("1234567890")},
         }},
    };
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

QQuickItem *findHomeView(QQuickItem *root) {
    if (root->property("selectedFolder").isValid() && root->property("selectedWallpaper").isValid()) {
        return root;
    }
    for (QQuickItem *child : root->childItems()) {
        if (QQuickItem *found = findHomeView(child)) {
            return found;
        }
    }
    return nullptr;
}

QColor centerColor(const QImage &frame, QQuickItem *item) {
    const QPointF center = item->mapToScene(QPointF(item->width() / 2, item->height() / 2));
    return frame.pixelColor(center.toPoint());
}

void expectRedAt(const QImage &frame, QQuickItem *item, const char *what) {
    const QColor pixel = centerColor(frame, item);
    if (pixel.red() > 200 && pixel.green() < 80 && pixel.blue() < 80) {
        return;
    }
    QFAIL(qPrintable(QStringLiteral("%1 center is not the red thumb: rgb(%2,%3,%4)")
                         .arg(QLatin1StringView(what))
                         .arg(pixel.red())
                         .arg(pixel.green())
                         .arg(pixel.blue())));
}

void expectRedTintAt(const QImage &frame, QQuickItem *item, const char *what) {
    const QColor pixel = centerColor(frame, item);
    if (pixel.red() > 40 && pixel.green() < pixel.red() / 2) {
        return;
    }
    QFAIL(qPrintable(QStringLiteral("%1 center is not the red thumb: rgb(%2,%3,%4)")
                         .arg(QLatin1StringView(what))
                         .arg(pixel.red())
                         .arg(pixel.green())
                         .arg(pixel.blue())));
}

QQuickItem *largestImage(const QList<QQuickItem *> &images) {
    QQuickItem *largest = nullptr;
    for (QQuickItem *image : images) {
        if (!largest || image->width() > largest->width()) {
            largest = image;
        }
    }
    return largest;
}

// AnimatedPreviewImage is now an Item wrapping poster/fallback/sprite children;
// collect only its root, identified by the stripSource property it alone exposes.
void collectImagesWithSource(QQuickItem *root, const QString &source, QList<QQuickItem *> &images) {
    if (root->property("source").toUrl().toString(QUrl::FullyEncoded) == source && root->property("status").isValid()
        && root->property("stripSource").isValid()) {
        images.append(root);
    }
    for (QQuickItem *child : root->childItems()) {
        collectImagesWithSource(child, source, images);
    }
}

void collectAnimatedPreviews(QQuickItem *root, QList<QQuickItem *> &previews) {
    if (root->property("stripSource").isValid() && root->property("useStrip").isValid()) {
        previews.append(root);
    }
    for (QQuickItem *child : root->childItems()) {
        collectAnimatedPreviews(child, previews);
    }
}

} // namespace

// ============================
// Entry point
// ============================

namespace {

[[maybe_unused]] const bool kRhiBackendSelected = [] {
    qputenv("QT_QUICK_BACKEND", "rhi");
    qputenv("QSG_RHI_BACKEND", "opengl");
    return true;
}();

} // namespace

// ============================
// Main logic
// ============================

class ThumbnailPreviewTest : public QObject {
    Q_OBJECT

  private slots:
    void cardLoadsRealThumbFile();
    void homeGridCardsLoadRealThumbFiles();
    void animatedGifPreviewAdvancesFrames();
    void previewGifWithoutThumbDoesNotPlay();
    void stripPreviewAdvancesFramesAndPausesInPerformanceMode();
};

void ThumbnailPreviewTest::cardLoadsRealThumbFile() {
    QTemporaryDir root;
    QVERIFY(root.isValid());
    const QString dir = root.filePath(QString::fromUtf8(kDirName));
    QVERIFY(QDir().mkpath(dir));
    const QString gifPath = writeTinyGif(dir);
    QVERIFY(!gifPath.isEmpty());

    FakeBackend backend;
    QVERIFY(backend.start());
    WallpaperModel model(&backend.client(), 340);
    model.reload();
    backend.reply(
        backend.nextRequest(),
        QJsonObject{{QStringLiteral("wallpapers"),
                     QJsonObject{{QString::fromLatin1(kFolderName),
                                  thumbEntry(QStringLiteral("wallpaper://") + gifPath, QStringLiteral("Thumb"))}}},
                    {QStringLiteral("workshopPathValid"), true},
                    {QStringLiteral("wallpaperEnginePathValid"), true}});
    QVERIFY(QTest::qWaitFor([&model] { return model.count() == 1; }, fake_backend::kWaitMs));

    QQmlEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("ctxWallpapers"), &model);
    QQmlComponent component(&engine);
    component.setData(kCardHostQml.toUtf8(), QUrl());
    QVERIFY2(component.isReady(), qPrintable(component.errorString()));
    QObject *host = component.create();
    QVERIFY(host);

    QQuickItem *card = nullptr;
    QVERIFY(QTest::qWaitFor(
        [host, &card] {
            card = qobject_cast<QQuickItem *>(host->property("card").value<QObject *>());
            return card != nullptr;
        },
        fake_backend::kWaitMs));

    const QString expectedUrl = QUrl::fromLocalFile(gifPath).toString(QUrl::FullyEncoded);
    QCOMPARE(card->property("preview").toString(), expectedUrl);
    QVERIFY2(QTest::qWaitFor([card] { return card->property("imageReady").toBool(); }, kImageWaitMs),
             qPrintable(QStringLiteral("image not ready, failed=%1").arg(card->property("imageFailed").toBool())));
    QVERIFY(!card->property("imageFailed").toBool());
    QVERIFY2(QTest::qWaitFor([card] { return card->property("revealed").toBool(); }, kImageWaitMs),
             "card never revealed");
    delete host;
}

void ThumbnailPreviewTest::homeGridCardsLoadRealThumbFiles() {
    QTemporaryDir root;
    QVERIFY(root.isValid());
    const QString dir = root.filePath(QString::fromUtf8(kDirName));
    QVERIFY(QDir().mkpath(dir));
    const QString gifPath = writeTinyGif(dir);
    QVERIFY(!gifPath.isEmpty());

    const QString thumbUrl = QStringLiteral("wallpaper://") + gifPath;
    const QJsonObject wallpapers{
        {QStringLiteral("1234567890"), thumbEntry(thumbUrl, QStringLiteral("Thumb"))},
        {QStringLiteral("1234567891"), thumbEntry(thumbUrl, QStringLiteral("Thumb Two"))},
    };

    home_fixture::HomeFixture fixture;
    QVERIFY(fixture.load(wallpapers));

    QQmlEngine engine;
    QQmlContext *context = engine.rootContext();
    context->setContextProperty(QStringLiteral("ctxI18n"), fixture.i18n());
    context->setContextProperty(QStringLiteral("ctxSettings"), fixture.settings());
    context->setContextProperty(QStringLiteral("ctxWallpapers"), fixture.wallpapers());
    context->setContextProperty(QStringLiteral("ctxLibrary"), fixture.library());
    context->setContextProperty(QStringLiteral("ctxScreens"), fixture.screens());
    context->setContextProperty(QStringLiteral("ctxPlaylists"), fixture.playlists());
    context->setContextProperty(QStringLiteral("ctxThemes"), fixture.themes());
    context->setContextProperty(QStringLiteral("ctxMarkup"), fixture.markup());
    context->setContextProperty(QStringLiteral("ctxProps"), fixture.properties());

    QQmlComponent component(&engine);
    component.setData(kHomeHostQml.toUtf8(), QUrl());
    QVERIFY2(component.isReady(), qPrintable(component.errorString()));
    QObject *host = component.create();
    QVERIFY(host);
    auto *window = qobject_cast<QQuickWindow *>(host);
    QVERIFY(window);
    QQuickItem *content = window->contentItem();
    QVERIFY(QTest::qWaitFor([content] { return !cardsIn(content).isEmpty(); }, kImageWaitMs));
    const QList<QQuickItem *> cards = cardsIn(content);
    QCOMPARE(cards.size(), 2);
    const QString expectedUrl = QUrl::fromLocalFile(gifPath).toString(QUrl::FullyEncoded);
    for (QQuickItem *card : cards) {
        QCOMPARE(card->property("preview").toString(), expectedUrl);
        QVERIFY2(QTest::qWaitFor([card] { return card->property("imageReady").toBool(); }, kImageWaitMs),
                 qPrintable(QStringLiteral("grid card %1 image not ready, failed=%2")
                                .arg(card->property("folderId").toString(), card->property("imageFailed").toString())));
    }

    QQuickItem *homeView = findHomeView(content);
    QVERIFY(homeView);
    homeView->setProperty("selectedFolder", QStringLiteral("1234567890"));
    QVERIFY(QTest::qWaitFor(
        [homeView] {
            return homeView->property("selectedWallpaper").isValid()
                   && !homeView->property("selectedWallpaper").isNull();
        },
        kImageWaitMs));
    QCOMPARE(fixture.properties()->property("wallpaperId").toString(), QStringLiteral("1234567890"));

    QList<QQuickItem *> images;
    collectImagesWithSource(content, expectedUrl, images);
    QVERIFY2(images.size() > cards.size(),
             qPrintable(QStringLiteral("only %1 images with the thumb source").arg(images.size())));
    for (QQuickItem *image : images) {
        QVERIFY2(
            QTest::qWaitFor([image] { return image->property("status").toInt() == 1; }, kImageWaitMs),
            qPrintable(QStringLiteral("image status=%1 in sidebar or grid").arg(image->property("status").toInt())));
    }
    for (QQuickItem *card : cards) {
        QVERIFY2(QTest::qWaitFor([card] { return card->property("revealed").toBool(); }, kImageWaitMs),
                 "grid card never revealed");
    }
    for (QQuickItem *image : images) {
        QVERIFY2(QTest::qWaitFor([image] { return image->opacity() >= 0.99; }, kImageWaitMs),
                 qPrintable(QStringLiteral("image opacity stuck at %1").arg(image->opacity())));
    }
    const QImage frame = window->grabWindow();
    for (QQuickItem *card : cards) {
        expectRedAt(frame, card, "grid card");
    }
    QQuickItem *sidebarImage = largestImage(images);
    expectRedTintAt(frame, sidebarImage, "sidebar preview");
    delete host;
}

void ThumbnailPreviewTest::animatedGifPreviewAdvancesFrames() {
    QTemporaryDir root;
    QVERIFY(root.isValid());
    const QString dir = root.filePath(QString::fromUtf8(kDirName));
    QVERIFY(QDir().mkpath(dir));
    const QString gifPath = writeAnimatedGif(dir);
    QVERIFY(!gifPath.isEmpty());

    FakeBackend backend;
    QVERIFY(backend.start());
    WallpaperModel model(&backend.client(), 340);
    model.reload();
    backend.reply(
        backend.nextRequest(),
        QJsonObject{{QStringLiteral("wallpapers"),
                     QJsonObject{{QString::fromLatin1(kFolderName),
                                  thumbEntry(QStringLiteral("wallpaper://") + gifPath, QStringLiteral("Thumb"))}}},
                    {QStringLiteral("workshopPathValid"), true},
                    {QStringLiteral("wallpaperEnginePathValid"), true}});
    QVERIFY(QTest::qWaitFor([&model] { return model.count() == 1; }, fake_backend::kWaitMs));

    QQmlEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("ctxWallpapers"), &model);
    QQmlComponent component(&engine);
    component.setData(kCardHostQml.toUtf8(), QUrl());
    QVERIFY2(component.isReady(), qPrintable(component.errorString()));
    QObject *host = component.create();
    QVERIFY(host);

    QQuickItem *card = nullptr;
    QVERIFY(QTest::qWaitFor(
        [host, &card] {
            card = qobject_cast<QQuickItem *>(host->property("card").value<QObject *>());
            return card != nullptr;
        },
        fake_backend::kWaitMs));
    QVERIFY2(QTest::qWaitFor([card] { return card->property("imageReady").toBool(); }, kImageWaitMs),
             qPrintable(QStringLiteral("image not ready, failed=%1").arg(card->property("imageFailed").toBool())));

    const QString expectedUrl = QUrl::fromLocalFile(gifPath).toString(QUrl::FullyEncoded);
    QList<QQuickItem *> images;
    collectImagesWithSource(card, expectedUrl, images);
    QCOMPARE(images.size(), 1);
    QQuickItem *image = images.first();
    QVERIFY2(QTest::qWaitFor([image] { return image->property("frameCount").toInt() > 1; }, kImageWaitMs),
             qPrintable(QStringLiteral("gif frameCount=%1").arg(image->property("frameCount").toInt())));
    QCOMPARE(image->property("frameCount").toInt(), 2);
    QVERIFY2(QTest::qWaitFor([image] { return image->property("status").toInt() == 1; }, kImageWaitMs),
             "gif preview should be Ready");
    QVERIFY2(QTest::qWaitFor([image] { return image->property("playing").toBool(); }, kImageWaitMs),
             "gif without strip should play");
    const int firstFrame = image->property("currentFrame").toInt();
    QVERIFY2(QTest::qWaitFor([image, firstFrame] { return image->property("currentFrame").toInt() != firstFrame; },
                             kImageWaitMs),
             qPrintable(QStringLiteral("gif currentFrame stuck at %1").arg(firstFrame)));

    QObject *theme =
        engine.singletonInstance<QObject *>(QLatin1StringView("LwpeGui.Theme"), QLatin1StringView("Theme"));
    QVERIFY2(theme, "Theme singleton not found");
    theme->setProperty("performanceMode", true);
    QVERIFY2(QTest::qWaitFor([image] { return !image->property("playing").toBool(); }, kImageWaitMs),
             "gif preview still playing in performance mode");
    theme->setProperty("performanceMode", false);
    QVERIFY2(QTest::qWaitFor([image] { return image->property("playing").toBool(); }, kImageWaitMs),
             "gif preview did not resume after performance mode");
    delete host;
}

void ThumbnailPreviewTest::previewGifWithoutThumbDoesNotPlay() {
    QTemporaryDir root;
    QVERIFY(root.isValid());
    const QString dir = root.filePath(QString::fromUtf8(kDirName));
    QVERIFY(QDir().mkpath(dir));
    const QString gifPath = writeAnimatedGif(dir);
    QVERIFY(!gifPath.isEmpty());

    const QJsonObject entry{
        {QStringLiteral("previewPath"), QStringLiteral("wallpaper://") + gifPath},
        {QStringLiteral("thumbPath"), QStringLiteral("")},
        {QStringLiteral("folderPath"), QStringLiteral("/canned/thumb")},
        {QStringLiteral("installDate"), 1700000100},
        {QStringLiteral("projectData"),
         QJsonObject{
             {QStringLiteral("title"), QStringLiteral("Thumb")},
             {QStringLiteral("type"), QStringLiteral("Scene")},
             {QStringLiteral("tags"), QJsonArray{}},
             {QStringLiteral("contentrating"), QStringLiteral("everyone")},
             {QStringLiteral("approved"), false},
             {QStringLiteral("workshopid"), QStringLiteral("1234567890")},
         }},
    };

    FakeBackend backend;
    QVERIFY(backend.start());
    WallpaperModel model(&backend.client(), 340);
    model.reload();
    backend.reply(backend.nextRequest(),
                  QJsonObject{{QStringLiteral("wallpapers"), QJsonObject{{QString::fromLatin1(kFolderName), entry}}},
                              {QStringLiteral("workshopPathValid"), true},
                              {QStringLiteral("wallpaperEnginePathValid"), true}});
    QVERIFY(QTest::qWaitFor([&model] { return model.count() == 1; }, fake_backend::kWaitMs));
    QCOMPARE(model.data(model.index(0), WallpaperModel::PreviewIsThumbRole).toBool(), false);

    QQmlEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("ctxWallpapers"), &model);
    QQmlComponent component(&engine);
    component.setData(kCardHostQml.toUtf8(), QUrl());
    QVERIFY2(component.isReady(), qPrintable(component.errorString()));
    QObject *host = component.create();
    QVERIFY(host);

    QQuickItem *card = nullptr;
    QVERIFY(QTest::qWaitFor(
        [host, &card] {
            card = qobject_cast<QQuickItem *>(host->property("card").value<QObject *>());
            return card != nullptr;
        },
        fake_backend::kWaitMs));
    QCOMPARE(card->property("previewIsThumb").toBool(), false);
    QVERIFY2(QTest::qWaitFor([card] { return card->property("imageReady").toBool(); }, kImageWaitMs),
             qPrintable(QStringLiteral("image not ready, failed=%1").arg(card->property("imageFailed").toBool())));

    const QString expectedUrl = QUrl::fromLocalFile(gifPath).toString(QUrl::FullyEncoded);
    QList<QQuickItem *> images;
    collectImagesWithSource(card, expectedUrl, images);
    QCOMPARE(images.size(), 1);
    QQuickItem *image = images.first();
    QCOMPARE(image->property("frameCount").toInt(), 1);
    QVERIFY2(!image->property("playing").toBool(), "preview gif without thumb must not play");
    QTest::qWait(300);
    QVERIFY2(image->property("status").toInt() == 1, "preview gif should be Ready");
    QVERIFY2(!image->property("playing").toBool(), "preview gif without thumb started playing");
    delete host;
}

void ThumbnailPreviewTest::stripPreviewAdvancesFramesAndPausesInPerformanceMode() {
    QTemporaryDir root;
    QVERIFY(root.isValid());
    const QString dir = root.filePath(QString::fromUtf8(kDirName));
    QVERIFY(QDir().mkpath(dir));
    const QString gifPath = writeAnimatedGif(dir);
    const QString posterPath = writePng(dir, "poster.png", kPosterPngBase64);
    const QString stripPath = writePng(dir, "strip.png", kStripPngBase64);
    QVERIFY(!gifPath.isEmpty());
    QVERIFY(!posterPath.isEmpty());
    QVERIFY(!stripPath.isEmpty());

    const QJsonObject entry{
        {QStringLiteral("previewPath"), QStringLiteral("wallpaper://") + gifPath},
        {QStringLiteral("thumbPath"), QStringLiteral("wallpaper://") + gifPath},
        {QStringLiteral("posterPath"), QStringLiteral("wallpaper://") + posterPath},
        {QStringLiteral("stripPath"), QStringLiteral("wallpaper://") + stripPath},
        {QStringLiteral("stripFrameWidth"), 16},
        {QStringLiteral("stripFrameHeight"), 16},
        {QStringLiteral("stripCols"), 2},
        {QStringLiteral("stripFrameCount"), 2},
        {QStringLiteral("stripFrameDurationMs"), 100},
        {QStringLiteral("folderPath"), QStringLiteral("/canned/strip")},
        {QStringLiteral("installDate"), 1700000100},
        {QStringLiteral("projectData"),
         QJsonObject{
             {QStringLiteral("title"), QStringLiteral("Strip")},
             {QStringLiteral("type"), QStringLiteral("Scene")},
             {QStringLiteral("tags"), QJsonArray{}},
             {QStringLiteral("contentrating"), QStringLiteral("everyone")},
             {QStringLiteral("approved"), false},
             {QStringLiteral("workshopid"), QStringLiteral("1234567890")},
         }},
    };

    FakeBackend backend;
    QVERIFY(backend.start());
    WallpaperModel model(&backend.client(), 340);
    model.reload();
    backend.reply(backend.nextRequest(),
                  QJsonObject{{QStringLiteral("wallpapers"), QJsonObject{{QString::fromLatin1(kFolderName), entry}}},
                              {QStringLiteral("workshopPathValid"), true},
                              {QStringLiteral("wallpaperEnginePathValid"), true}});
    QVERIFY(QTest::qWaitFor([&model] { return model.count() == 1; }, fake_backend::kWaitMs));

    QQmlEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("ctxWallpapers"), &model);
    QQmlComponent component(&engine);
    component.setData(kCardHostQml.toUtf8(), QUrl());
    QVERIFY2(component.isReady(), qPrintable(component.errorString()));
    QObject *host = component.create();
    QVERIFY(host);

    QQuickItem *card = nullptr;
    QVERIFY(QTest::qWaitFor(
        [host, &card] {
            card = qobject_cast<QQuickItem *>(host->property("card").value<QObject *>());
            return card != nullptr;
        },
        fake_backend::kWaitMs));
    QCOMPARE(card->property("poster").toString(), QUrl::fromLocalFile(posterPath).toString(QUrl::FullyEncoded));
    QCOMPARE(card->property("strip").toString(), QUrl::fromLocalFile(stripPath).toString(QUrl::FullyEncoded));
    QCOMPARE(card->property("stripFrameCount").toInt(), 2);

    // The poster still loads instantly and reveals the card before the sprite plays.
    QVERIFY2(QTest::qWaitFor([card] { return card->property("imageReady").toBool(); }, kImageWaitMs),
             qPrintable(QStringLiteral("poster not ready, failed=%1").arg(card->property("imageFailed").toBool())));
    QVERIFY(!card->property("imageFailed").toBool());
    QVERIFY2(QTest::qWaitFor([card] { return card->property("revealed").toBool(); }, kImageWaitMs),
             "card never revealed from poster");

    QList<QQuickItem *> previews;
    collectAnimatedPreviews(card, previews);
    QCOMPARE(previews.size(), 1);
    QQuickItem *preview = previews.first();
    QVERIFY(preview->property("useStrip").toBool());
    QCOMPARE(preview->property("frameCount").toInt(), 2);
    QVERIFY2(QTest::qWaitFor([preview] { return preview->property("stripReady").toBool(); }, kImageWaitMs),
             "strip probe never became ready");
    QVERIFY2(QTest::qWaitFor([preview] { return preview->property("playing").toBool(); }, kImageWaitMs),
             "strip sprite never started playing");
    const int firstFrame = preview->property("currentFrame").toInt();
    QVERIFY2(QTest::qWaitFor([preview, firstFrame] { return preview->property("currentFrame").toInt() != firstFrame; },
                             kImageWaitMs),
             qPrintable(QStringLiteral("strip currentFrame stuck at %1").arg(firstFrame)));

    QObject *theme =
        engine.singletonInstance<QObject *>(QLatin1StringView("LwpeGui.Theme"), QLatin1StringView("Theme"));
    QVERIFY2(theme, "Theme singleton not found");
    theme->setProperty("performanceMode", true);
    QVERIFY2(QTest::qWaitFor([preview] { return !preview->property("playing").toBool(); }, kImageWaitMs),
             "strip preview still playing in performance mode");
    theme->setProperty("performanceMode", false);
    QVERIFY2(QTest::qWaitFor([preview] { return preview->property("playing").toBool(); }, kImageWaitMs),
             "strip preview did not resume after performance mode");
    delete host;
}

LWPE_GUI_REGISTER_TEST(ThumbnailPreviewTest)
#include "tst_thumbnail_preview.moc"
