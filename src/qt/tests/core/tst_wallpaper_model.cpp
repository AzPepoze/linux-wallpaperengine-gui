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
                         }},
                    });
    QVERIFY(QTest::qWaitFor([&] { return changed.count() == 1; }, kWaitMs));

    QCOMPARE(changed.at(0).at(0).value<QModelIndex>().row(), 1);
    QCOMPARE(changed.at(0).at(1).value<QModelIndex>().row(), 1);
    const QList<int> expectedRoles{WallpaperModel::PreviewRole, WallpaperModel::PreviewIsThumbRole};
    QCOMPARE(changed.at(0).at(2).value<QList<int>>(), expectedRoles);
    QCOMPARE(model.data(model.index(1), WallpaperModel::PreviewIsThumbRole).toBool(), true);
    QCOMPARE(model.data(model.index(1), WallpaperModel::PreviewRole).toString(),
             QStringLiteral("file:///cache/b.webp"));
    QCOMPARE(model.data(model.index(0), WallpaperModel::PreviewRole).toString(),
             QStringLiteral("file:///cache/a.png"));
    QCOMPARE(model.data(model.index(0), WallpaperModel::PreviewIsThumbRole).toBool(), false);
}

QTEST_GUILESS_MAIN(TstWallpaperModel)
#include "tst_wallpaper_model.moc"
