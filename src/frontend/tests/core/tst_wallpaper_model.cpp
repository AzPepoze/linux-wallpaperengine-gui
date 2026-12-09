#include "backend_client.h"
#include "wallpaper_model.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

constexpr int kWaitMs = 3000;
constexpr int kThumbSize = 340;

} // namespace

// ============================
// Helpers
// ============================

namespace {

void writeLine(QLocalSocket *peer, const QJsonObject &message) {
    peer->write(QJsonDocument(message).toJson(QJsonDocument::Compact) + '\n');
}

} // namespace

// ============================
// Tests
// ============================

class TstWallpaperModel : public QObject {
    Q_OBJECT

  private slots:
    void reloadSendsThumbSizeAndUsesThumbnailForPreview();
    void thumbnailReadyUpdatesOnlyMatchingRow();
};

void TstWallpaperModel::reloadSendsThumbSizeAndUsesThumbnailForPreview() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    QLocalServer server;
    QVERIFY(server.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(server.fullServerName());
    WallpaperModel model(&client, kThumbSize);
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(server.waitForNewConnection(kWaitMs));
    QLocalSocket *peer = server.nextPendingConnection();
    QVERIFY(peer);

    model.reload();
    QVERIFY(QTest::qWaitFor([&] { return peer->canReadLine(); }, kWaitMs));
    const QJsonObject request = QJsonDocument::fromJson(peer->readLine()).object();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("load-wallpapers"));
    QCOMPARE(request.value(QStringLiteral("params")).toObject().value(QStringLiteral("thumbSize")).toInt(),
             kThumbSize);

    const QJsonObject wallpapers{
        {QStringLiteral("a-folder"),
         QJsonObject{
             {QStringLiteral("previewPath"), QStringLiteral("wallpaper:///cache/a.png")},
             {QStringLiteral("thumbPath"), QStringLiteral("wallpaper:///cache/a.webp")},
             {QStringLiteral("posterPath"), QStringLiteral("wallpaper:///cache/a-poster.png")},
             {QStringLiteral("stripPath"), QStringLiteral("wallpaper:///cache/a-strip.png")},
             {QStringLiteral("stripFrameWidth"), 64},
             {QStringLiteral("stripFrameHeight"), 48},
             {QStringLiteral("stripCols"), 3},
             {QStringLiteral("stripFrameCount"), 7},
             {QStringLiteral("stripFrameDurationMs"), 33},
             {QStringLiteral("stripLoopCount"), -1},
             {QStringLiteral("projectData"), QJsonObject{{QStringLiteral("title"), QStringLiteral("Alpha")}}},
         }},
        {QStringLiteral("b-folder"),
         QJsonObject{
             {QStringLiteral("previewPath"), QStringLiteral("wallpaper:///cache/b.png")},
             {QStringLiteral("stripFrameWidth"), -5},
             {QStringLiteral("stripFrameCount"), 0},
             {QStringLiteral("projectData"), QJsonObject{{QStringLiteral("title"), QStringLiteral("Beta")}}},
         }},
    };
    writeLine(peer, QJsonObject{
                        {QStringLiteral("id"), request.value(QStringLiteral("id")).toInt()},
                        {QStringLiteral("result"), QJsonObject{{QStringLiteral("wallpapers"), wallpapers}}},
                    });

    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, kWaitMs));
    const QModelIndex alpha = model.index(0);
    const QModelIndex beta = model.index(1);
    QCOMPARE(model.data(alpha, WallpaperModel::IdRole).toString(), QStringLiteral("a-folder"));
    QCOMPARE(model.data(beta, WallpaperModel::IdRole).toString(), QStringLiteral("b-folder"));
    QCOMPARE(model.data(alpha, WallpaperModel::PreviewRole).toString(),
             QStringLiteral("file:///cache/a.webp"));
    QCOMPARE(model.data(beta, WallpaperModel::PreviewRole).toString(), QStringLiteral("file:///cache/b.png"));
    QCOMPARE(model.data(alpha, WallpaperModel::PreviewIsThumbRole).toBool(), true);
    QCOMPARE(model.data(beta, WallpaperModel::PreviewIsThumbRole).toBool(), false);
    QCOMPARE(model.roleNames().value(WallpaperModel::PreviewIsThumbRole), QByteArray("previewIsThumb"));
    QCOMPARE(model.data(alpha, WallpaperModel::PosterRole).toString(), QStringLiteral("file:///cache/a-poster.png"));
    QCOMPARE(model.data(alpha, WallpaperModel::StripRole).toString(), QStringLiteral("file:///cache/a-strip.png"));
    QCOMPARE(model.data(alpha, WallpaperModel::StripFrameWidthRole).toInt(), 64);
    QCOMPARE(model.data(alpha, WallpaperModel::StripFrameHeightRole).toInt(), 48);
    QCOMPARE(model.data(alpha, WallpaperModel::StripColsRole).toInt(), 3);
    QCOMPARE(model.data(alpha, WallpaperModel::StripFrameCountRole).toInt(), 7);
    QCOMPARE(model.data(alpha, WallpaperModel::StripFrameDurationMsRole).toInt(), 33);
    QCOMPARE(model.data(alpha, WallpaperModel::StripLoopCountRole).toInt(), -1);
    QCOMPARE(model.roleNames().value(WallpaperModel::PosterRole), QByteArray("poster"));
    QCOMPARE(model.roleNames().value(WallpaperModel::StripRole), QByteArray("strip"));
    QCOMPARE(model.roleNames().value(WallpaperModel::StripFrameWidthRole), QByteArray("stripFrameWidth"));
    QCOMPARE(model.roleNames().value(WallpaperModel::StripLoopCountRole), QByteArray("stripLoopCount"));
    // Poster falls back to the current preview value (thumb, else previewPath) when posterPath is empty.
    QCOMPARE(model.data(beta, WallpaperModel::PosterRole).toString(), QStringLiteral("file:///cache/b.png"));
    QCOMPARE(model.data(beta, WallpaperModel::StripRole).toString(), QStringLiteral(""));
    QCOMPARE(model.data(beta, WallpaperModel::StripFrameWidthRole).toInt(), 0);
    QCOMPARE(model.data(beta, WallpaperModel::StripFrameCountRole).toInt(), 0);
    QCOMPARE(model.data(beta, WallpaperModel::StripLoopCountRole).toInt(), 0);
}

void TstWallpaperModel::thumbnailReadyUpdatesOnlyMatchingRow() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    QLocalServer server;
    QVERIFY(server.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(server.fullServerName());
    WallpaperModel model(&client, kThumbSize);
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(server.waitForNewConnection(kWaitMs));
    QLocalSocket *peer = server.nextPendingConnection();
    QVERIFY(peer);

    model.reload();
    QVERIFY(QTest::qWaitFor([&] { return peer->canReadLine(); }, kWaitMs));
    const QJsonObject request = QJsonDocument::fromJson(peer->readLine()).object();
    const QJsonObject wallpapers{
        {QStringLiteral("a-folder"),
         QJsonObject{
             {QStringLiteral("previewPath"), QStringLiteral("wallpaper:///cache/a.png")},
             {QStringLiteral("projectData"), QJsonObject{{QStringLiteral("title"), QStringLiteral("Alpha")}}},
         }},
        {QStringLiteral("b-folder"),
         QJsonObject{
             {QStringLiteral("previewPath"), QStringLiteral("wallpaper:///cache/b.png")},
             {QStringLiteral("projectData"), QJsonObject{{QStringLiteral("title"), QStringLiteral("Beta")}}},
         }},
    };
    writeLine(peer, QJsonObject{
                        {QStringLiteral("id"), request.value(QStringLiteral("id")).toInt()},
                        {QStringLiteral("result"), QJsonObject{{QStringLiteral("wallpapers"), wallpapers}}},
                    });
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, kWaitMs));
    QCOMPARE(model.data(model.index(1), WallpaperModel::PreviewIsThumbRole).toBool(), false);

    QSignalSpy changed(&model, &QAbstractItemModel::dataChanged);
    writeLine(peer, QJsonObject{
                        {QStringLiteral("method"), QStringLiteral("thumbnail-ready")},
                        {QStringLiteral("params"),
                         QJsonObject{
                             {QStringLiteral("id"), QStringLiteral("missing-folder")},
                             {QStringLiteral("thumbPath"), QStringLiteral("wallpaper:///cache/missing.webp")},
                         }},
                    });
    writeLine(peer, QJsonObject{
                        {QStringLiteral("method"), QStringLiteral("thumbnail-ready")},
                        {QStringLiteral("params"),
                         QJsonObject{
                             {QStringLiteral("id"), QStringLiteral("b-folder")},
                             {QStringLiteral("thumbPath"), QStringLiteral("wallpaper:///cache/b.webp")},
                             {QStringLiteral("posterPath"), QStringLiteral("wallpaper:///cache/b-poster.png")},
                             {QStringLiteral("stripPath"), QStringLiteral("wallpaper:///cache/b-strip.png")},
                             {QStringLiteral("stripFrameWidth"), 32},
                             {QStringLiteral("stripFrameHeight"), 24},
                             {QStringLiteral("stripCols"), 2},
                             {QStringLiteral("stripFrameCount"), 4},
                             {QStringLiteral("stripFrameDurationMs"), 50},
                             {QStringLiteral("stripLoopCount"), -1},
                         }},
                    });
    QVERIFY(QTest::qWaitFor([&] { return changed.count() == 1; }, kWaitMs));

    QCOMPARE(changed.at(0).at(0).value<QModelIndex>().row(), 1);
    QCOMPARE(changed.at(0).at(1).value<QModelIndex>().row(), 1);
    const QList<int> expectedRoles{WallpaperModel::PreviewRole, WallpaperModel::PreviewIsThumbRole, WallpaperModel::PosterRole, WallpaperModel::StripRole, WallpaperModel::StripFrameWidthRole, WallpaperModel::StripFrameHeightRole, WallpaperModel::StripColsRole, WallpaperModel::StripFrameCountRole, WallpaperModel::StripFrameDurationMsRole, WallpaperModel::StripLoopCountRole};
    QCOMPARE(changed.at(0).at(2).value<QList<int>>(), expectedRoles);
    QCOMPARE(model.data(model.index(1), WallpaperModel::PreviewIsThumbRole).toBool(), true);
    QCOMPARE(model.data(model.index(1), WallpaperModel::PreviewRole).toString(),
             QStringLiteral("file:///cache/b.webp"));
    QCOMPARE(model.data(model.index(1), WallpaperModel::PosterRole).toString(),
             QStringLiteral("file:///cache/b-poster.png"));
    QCOMPARE(model.data(model.index(1), WallpaperModel::StripRole).toString(),
             QStringLiteral("file:///cache/b-strip.png"));
    QCOMPARE(model.data(model.index(1), WallpaperModel::StripFrameWidthRole).toInt(), 32);
    QCOMPARE(model.data(model.index(1), WallpaperModel::StripFrameHeightRole).toInt(), 24);
    QCOMPARE(model.data(model.index(1), WallpaperModel::StripColsRole).toInt(), 2);
    QCOMPARE(model.data(model.index(1), WallpaperModel::StripFrameCountRole).toInt(), 4);
    QCOMPARE(model.data(model.index(1), WallpaperModel::StripFrameDurationMsRole).toInt(), 50);
    QCOMPARE(model.data(model.index(1), WallpaperModel::StripLoopCountRole).toInt(), -1);
    QCOMPARE(model.data(model.index(0), WallpaperModel::PreviewRole).toString(),
             QStringLiteral("file:///cache/a.png"));
    QCOMPARE(model.data(model.index(0), WallpaperModel::PreviewIsThumbRole).toBool(), false);
    QCOMPARE(model.data(model.index(0), WallpaperModel::StripRole).toString(), QStringLiteral(""));
    QCOMPARE(model.data(model.index(0), WallpaperModel::PosterRole).toString(), QStringLiteral("file:///cache/a.png"));
}

WPE_REGISTER_TEST(TstWallpaperModel)
#include "tst_wallpaper_model.moc"
