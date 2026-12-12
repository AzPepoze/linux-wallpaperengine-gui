#include "backend_client.h"
#include "wallpaper_model.h"
#include "../home/fake_backend.h"

#include <QDateTime>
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
// Mirrors kInsertBatchSize in wallpaper_model.cpp.
constexpr int kInsertBatchSize = 24;
constexpr int kLargeWallpaperCount = 100;

} // namespace

// ============================
// Helpers
// ============================

namespace {

void writeLine(QLocalSocket *peer, const QJsonObject &message) {
    peer->write(QJsonDocument(message).toJson(QJsonDocument::Compact) + '\n');
}

// Answers a load-wallpapers request as the backend does: an empty reply, then the list in batches and a done event.
void writeWallpaperStream(QLocalSocket *peer, int requestId, const QJsonObject &wallpapers,
                          const QJsonObject &metadata = {}, int streamId = 1) {
    for (const QJsonObject &message : wallpaperStreamMessages(requestId, wallpapers, metadata, streamId)) {
        writeLine(peer, message);
    }
}

} // namespace

// ============================
// Tests
// ============================

class TstWallpaperModel : public QObject {
    Q_OBJECT

  private slots:
    void reloadSendsThumbSizeAndUsesThumbnailForPreview();
    void modelInsertsInBatchesFirstBatchBeforeRest();
    void thumbnailReadyUpdatesOnlyMatchingRow();
    void parsesProjectFieldsIntoRoles();
    void folderSizeReplyUpdatesFolderSizeRole();
    void staleReloadReplyDoesNotOverwritePathValidity();
    void streamedBatchesFillListUntilDone();
    void refreshKeepsRowsUntilStreamDone();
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
    QCOMPARE(request.value(QStringLiteral("params")).toObject().value(QStringLiteral("thumbSize")).toInt(), kThumbSize);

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
    writeWallpaperStream(peer, request.value(QStringLiteral("id")).toInt(), wallpapers);

    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, kWaitMs));
    const QModelIndex alpha = model.index(0);
    const QModelIndex beta = model.index(1);
    QCOMPARE(model.data(alpha, WallpaperModel::IdRole).toString(), QStringLiteral("a-folder"));
    QCOMPARE(model.data(beta, WallpaperModel::IdRole).toString(), QStringLiteral("b-folder"));
    QCOMPARE(model.data(alpha, WallpaperModel::PreviewRole).toString(), QStringLiteral("file:///cache/a.webp"));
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

void TstWallpaperModel::modelInsertsInBatchesFirstBatchBeforeRest() {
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

    QJsonObject wallpapers;
    for (int index = 0; index < kLargeWallpaperCount; ++index) {
        const QString folder = QStringLiteral("folder-%1").arg(index, 3, 10, QLatin1Char('0'));
        wallpapers.insert(
            folder,
            QJsonObject{
                {QStringLiteral("previewPath"), QStringLiteral("wallpaper:///cache/%1.png").arg(folder)},
                {QStringLiteral("projectData"),
                 QJsonObject{{QStringLiteral("title"), QStringLiteral("Item %1").arg(index, 3, 10, QLatin1Char('0'))}}},
            });
    }

    QSignalSpy inserted(&model, &QAbstractItemModel::rowsInserted);
    const qint64 replyMs = QDateTime::currentDateTime().toMSecsSinceEpoch();
    writeWallpaperStream(peer, request.value(QStringLiteral("id")).toInt(), wallpapers);
    QVERIFY(inserted.wait(kWaitMs));
    const qint64 firstBatchMs = QDateTime::currentDateTime().toMSecsSinceEpoch() - replyMs;
    QVERIFY(model.count() >= kInsertBatchSize);
    QVERIFY(firstBatchMs < kWaitMs);

    // The first insertion is exactly one batch, not the whole list.
    const int firstLast = inserted.at(0).at(2).toInt();
    const int firstFirst = inserted.at(0).at(1).toInt();
    QCOMPARE(firstLast - firstFirst + 1, kInsertBatchSize);
    QCOMPARE(firstFirst, 0);

    QVERIFY(QTest::qWaitFor([&] { return model.count() == kLargeWallpaperCount; }, kWaitMs));
    QVERIFY(QTest::qWaitFor([&] { return !model.loading(); }, kWaitMs));
    // The rest arrived in later batches, on later frames.
    QVERIFY(inserted.count() >= 2);
    int insertedTotal = 0;
    for (const QList<QVariant> &signal : inserted) {
        insertedTotal += signal.at(2).toInt() - signal.at(1).toInt() + 1;
    }
    QCOMPARE(insertedTotal, kLargeWallpaperCount);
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
    writeWallpaperStream(peer, request.value(QStringLiteral("id")).toInt(), wallpapers);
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
    const QList<int> expectedRoles{WallpaperModel::PreviewRole,
                                   WallpaperModel::PreviewIsThumbRole,
                                   WallpaperModel::PosterRole,
                                   WallpaperModel::StripRole,
                                   WallpaperModel::StripFrameWidthRole,
                                   WallpaperModel::StripFrameHeightRole,
                                   WallpaperModel::StripColsRole,
                                   WallpaperModel::StripFrameCountRole,
                                   WallpaperModel::StripFrameDurationMsRole,
                                   WallpaperModel::StripLoopCountRole};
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
    QCOMPARE(model.data(model.index(0), WallpaperModel::PreviewRole).toString(), QStringLiteral("file:///cache/a.png"));
    QCOMPARE(model.data(model.index(0), WallpaperModel::PreviewIsThumbRole).toBool(), false);
    QCOMPARE(model.data(model.index(0), WallpaperModel::StripRole).toString(), QStringLiteral(""));
    QCOMPARE(model.data(model.index(0), WallpaperModel::PosterRole).toString(), QStringLiteral("file:///cache/a.png"));
}

void TstWallpaperModel::parsesProjectFieldsIntoRoles() {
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

    // Shaped like the Go WallpaperData JSON: numeric version and workshopid, mixed-case type.
    const QJsonObject workshopItem{
        {QStringLiteral("previewPath"), QStringLiteral("wallpaper:///cache/w.png")},
        {QStringLiteral("installDate"), static_cast<qint64>(1700000200)},
        {QStringLiteral("folderPath"), QStringLiteral("/library/workshop/content/431960/2901582518")},
        {QStringLiteral("projectData"),
         QJsonObject{
             {QStringLiteral("title"), QStringLiteral("Workshop Scene")},
             {QStringLiteral("description"), QStringLiteral("[b]Bold[/b] text")},
             {QStringLiteral("file"), QStringLiteral("scene.json")},
             {QStringLiteral("type"), QStringLiteral("Scene")},
             {QStringLiteral("contentrating"), QStringLiteral("Everyone")},
             {QStringLiteral("tags"), QJsonArray{QStringLiteral("Anime"), QStringLiteral("Night")}},
             {QStringLiteral("version"), 4},
             {QStringLiteral("workshopid"), static_cast<qint64>(2901582518)},
             {QStringLiteral("approved"), true},
         }},
    };
    const QJsonObject localItem{
        {QStringLiteral("previewPath"), QStringLiteral("wallpaper:///cache/l.png")},
        {QStringLiteral("projectData"),
         QJsonObject{
             {QStringLiteral("title"), QStringLiteral("Local Video")},
             {QStringLiteral("file"), QStringLiteral("clip.mp4")},
             {QStringLiteral("type"), QStringLiteral("video")},
             {QStringLiteral("version"), QStringLiteral("1.2")},
         }},
    };
    writeWallpaperStream(peer, request.value(QStringLiteral("id")).toInt(),
                         QJsonObject{
                             {QStringLiteral("2901582518"), workshopItem},
                             {QStringLiteral("local-video"), localItem},
                         });
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, kWaitMs));

    // Rows are sorted by title: "Local Video" first, "Workshop Scene" second.
    const QModelIndex local = model.index(0);
    const QModelIndex workshop = model.index(1);
    QCOMPARE(model.data(local, WallpaperModel::IdRole).toString(), QStringLiteral("local-video"));
    QCOMPARE(model.data(local, WallpaperModel::FileRole).toString(), QStringLiteral("clip.mp4"));
    QCOMPARE(model.data(local, WallpaperModel::VersionRole).toString(), QStringLiteral("1.2"));
    QCOMPARE(model.data(local, WallpaperModel::DescriptionRole).toString(), QString());
    QCOMPARE(model.data(local, WallpaperModel::WorkshopIdRole).toString(), QString());
    QCOMPARE(model.data(local, WallpaperModel::WorkshopRole).toBool(), false);

    QCOMPARE(model.data(workshop, WallpaperModel::IdRole).toString(), QStringLiteral("2901582518"));
    QCOMPARE(model.data(workshop, WallpaperModel::DescriptionRole).toString(), QStringLiteral("[b]Bold[/b] text"));
    QCOMPARE(model.data(workshop, WallpaperModel::FileRole).toString(), QStringLiteral("scene.json"));
    QCOMPARE(model.data(workshop, WallpaperModel::VersionRole).toString(), QStringLiteral("4"));
    QCOMPARE(model.data(workshop, WallpaperModel::WorkshopIdRole).toString(), QStringLiteral("2901582518"));
    QCOMPARE(model.data(workshop, WallpaperModel::TypeRole).toString(), QStringLiteral("scene"));
    QCOMPARE(model.data(workshop, WallpaperModel::ContentRatingRole).toString(), QStringLiteral("everyone"));
    QCOMPARE(model.data(workshop, WallpaperModel::TagsRole).toStringList(),
             QStringList({QStringLiteral("Anime"), QStringLiteral("Night")}));
    QCOMPARE(model.data(workshop, WallpaperModel::ApprovedRole).toBool(), true);
    QCOMPARE(model.data(workshop, WallpaperModel::WorkshopRole).toBool(), true);
    QCOMPARE(model.data(workshop, WallpaperModel::InstallDateRole).toLongLong(), 1700000200LL);
    QCOMPARE(model.data(workshop, WallpaperModel::FolderPathRole).toString(),
             QStringLiteral("/library/workshop/content/431960/2901582518"));
    QCOMPARE(model.data(workshop, WallpaperModel::FolderSizeRole).toLongLong(), 0LL);
    QCOMPARE(model.roleNames().value(WallpaperModel::WorkshopIdRole), QByteArray("workshopId"));
    QCOMPARE(model.roleNames().value(WallpaperModel::FolderSizeRole), QByteArray("folderSize"));
}

void TstWallpaperModel::folderSizeReplyUpdatesFolderSizeRole() {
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
    const QJsonObject loadRequest = QJsonDocument::fromJson(peer->readLine()).object();
    writeWallpaperStream(peer, loadRequest.value(QStringLiteral("id")).toInt(),
                         QJsonObject{{QStringLiteral("a-folder"),
                                      QJsonObject{{QStringLiteral("projectData"),
                                                   QJsonObject{{QStringLiteral("title"), QStringLiteral("Alpha")}}}}}});
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1; }, kWaitMs));

    model.loadFolderSize(QStringLiteral("a-folder"));
    QVERIFY(QTest::qWaitFor([&] { return peer->canReadLine(); }, kWaitMs));
    const QJsonObject sizeRequest = QJsonDocument::fromJson(peer->readLine()).object();
    QCOMPARE(sizeRequest.value(QStringLiteral("method")).toString(), QStringLiteral("get-wallpaper-size"));
    QCOMPARE(sizeRequest.value(QStringLiteral("params")).toObject().value(QStringLiteral("id")).toString(),
             QStringLiteral("a-folder"));

    QSignalSpy changed(&model, &QAbstractItemModel::dataChanged);
    writeLine(peer, QJsonObject{
                        {QStringLiteral("id"), sizeRequest.value(QStringLiteral("id")).toInt()},
                        {QStringLiteral("result"),
                         QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("size"), 1572864}}},
                    });
    QVERIFY(QTest::qWaitFor([&] { return changed.count() == 1; }, kWaitMs));
    QCOMPARE(model.data(model.index(0), WallpaperModel::FolderSizeRole).toLongLong(), 1572864LL);
    QCOMPARE(changed.at(0).at(2).value<QList<int>>(), QList<int>{WallpaperModel::FolderSizeRole});
}

void TstWallpaperModel::staleReloadReplyDoesNotOverwritePathValidity() {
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

    const auto nextRequestId = [&]() {
        if (!QTest::qWaitFor([&] { return peer->canReadLine(); }, kWaitMs)) {
            return -1;
        }
        return QJsonDocument::fromJson(peer->readLine()).object().value(QStringLiteral("id")).toInt();
    };
    const auto reply = [&](int id, bool workshopPathValid) {
        const QJsonObject wallpapers{
            {QStringLiteral("a-folder"),
             QJsonObject{
                 {QStringLiteral("previewPath"), QStringLiteral("wallpaper:///cache/a.png")},
                 {QStringLiteral("projectData"), QJsonObject{{QStringLiteral("title"), QStringLiteral("Alpha")}}},
             }},
        };
        writeWallpaperStream(peer, id, wallpapers,
                             QJsonObject{{QStringLiteral("workshopPathValid"), workshopPathValid},
                                         {QStringLiteral("wallpaperEnginePathValid"), workshopPathValid}});
    };

    model.reload();
    const int firstId = nextRequestId();
    model.reload();
    const int secondId = nextRequestId();

    // The newest reply lands first and marks the workshop path valid.
    reply(secondId, true);
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1 && model.workshopPathValid(); }, kWaitMs));

    // The stale earlier reply must not overwrite the refreshed flags.
    reply(firstId, false);
    QTest::qWait(200);
    QCOMPARE(model.workshopPathValid(), true);
    QCOMPARE(model.wallpaperEnginePathValid(), true);
    QCOMPARE(model.count(), 1);

    // A later reload still refreshes the flags in both directions.
    model.reload();
    reply(nextRequestId(), false);
    QVERIFY(QTest::qWaitFor([&] { return !model.workshopPathValid(); }, kWaitMs));
    model.reload();
    reply(nextRequestId(), true);
    QVERIFY(QTest::qWaitFor([&] { return model.workshopPathValid(); }, kWaitMs));
    QCOMPARE(model.wallpaperEnginePathValid(), true);
}

void TstWallpaperModel::streamedBatchesFillListUntilDone() {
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
    QVERIFY(model.loading());
    QVERIFY(QTest::qWaitFor([&] { return peer->canReadLine(); }, kWaitMs));
    const QJsonObject request = QJsonDocument::fromJson(peer->readLine()).object();
    constexpr int kStreamId = 5;
    writeLine(peer, QJsonObject{
                        {QStringLiteral("id"), request.value(QStringLiteral("id")).toInt()},
                        {QStringLiteral("result"), QJsonObject{{QStringLiteral("wallpapers"), QJsonObject{}},
                                                               {QStringLiteral("streamId"), kStreamId}}},
                    });

    const auto folder = [](const QString &name, const QString &title) {
        return QJsonObject{
            {name, QJsonObject{{QStringLiteral("projectData"), QJsonObject{{QStringLiteral("title"), title}}}}}};
    };
    writeLine(peer, wallpaperBatchEvent(kStreamId, folder(QStringLiteral("alpha"), QStringLiteral("Alpha")), false));
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1; }, kWaitMs));
    QVERIFY(model.loading());

    // A batch from another stream must not land in this list, even when it claims to be done.
    writeLine(peer, wallpaperBatchEvent(kStreamId - 1, folder(QStringLiteral("stale"), QStringLiteral("Stale")), true));
    writeLine(peer, wallpaperBatchEvent(kStreamId, folder(QStringLiteral("beta"), QStringLiteral("Beta")), false));
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, kWaitMs));
    QVERIFY(model.loading());

    writeLine(peer, wallpaperBatchEvent(kStreamId, QJsonObject{}, true));
    QVERIFY(QTest::qWaitFor([&] { return !model.loading(); }, kWaitMs));
    QCOMPARE(model.count(), 2);
    QCOMPARE(model.titleFor(QStringLiteral("stale")), QStringLiteral("stale"));
}

void TstWallpaperModel::refreshKeepsRowsUntilStreamDone() {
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

    const auto nextRequestId = [&]() {
        if (!QTest::qWaitFor([&] { return peer->canReadLine(); }, kWaitMs)) {
            return -1;
        }
        return QJsonDocument::fromJson(peer->readLine()).object().value(QStringLiteral("id")).toInt();
    };
    const auto folder = [](const QString &name, const QString &title) {
        return QJsonObject{
            {name, QJsonObject{{QStringLiteral("projectData"), QJsonObject{{QStringLiteral("title"), title}}}}}};
    };
    const auto merged = [](QJsonObject a, const QJsonObject &b) {
        for (auto it = b.constBegin(); it != b.constEnd(); ++it) {
            a.insert(it.key(), it.value());
        }
        return a;
    };

    // First load: the list fills and loading ends.
    model.reload();
    writeWallpaperStream(peer, nextRequestId(),
                         merged(folder(QStringLiteral("alpha"), QStringLiteral("Alpha")),
                                folder(QStringLiteral("beta"), QStringLiteral("Beta"))));
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2 && !model.loading(); }, kWaitMs));

    // Refresh: the old rows stay visible and loading is true while the new stream arrives.
    QSignalSpy reset(&model, &QAbstractItemModel::modelReset);
    model.reload();
    QVERIFY(model.loading());
    QCOMPARE(model.count(), 2);
    const int refreshId = nextRequestId();
    constexpr int kRefreshStreamId = 2;
    writeLine(peer, QJsonObject{
                        {QStringLiteral("id"), refreshId},
                        {QStringLiteral("result"), QJsonObject{{QStringLiteral("wallpapers"), QJsonObject{}},
                                                               {QStringLiteral("streamId"), kRefreshStreamId}}},
                    });
    writeLine(peer,
              wallpaperBatchEvent(kRefreshStreamId, folder(QStringLiteral("gamma"), QStringLiteral("Gamma")), false));
    QTest::qWait(50);
    QCOMPARE(model.count(), 2);
    QCOMPARE(reset.count(), 0);
    QVERIFY(model.loading());

    // Done swaps in the new set in one reset.
    writeLine(peer, wallpaperBatchEvent(kRefreshStreamId,
                                        merged(folder(QStringLiteral("delta"), QStringLiteral("Delta")),
                                               folder(QStringLiteral("epsilon"), QStringLiteral("Epsilon"))),
                                        true));
    QVERIFY(QTest::qWaitFor([&] { return !model.loading(); }, kWaitMs));
    QCOMPARE(reset.count(), 1);
    QCOMPARE(model.count(), 3);
    QCOMPARE(model.data(model.index(0), WallpaperModel::IdRole).toString(), QStringLiteral("gamma"));
    QCOMPARE(model.data(model.index(1), WallpaperModel::IdRole).toString(), QStringLiteral("delta"));
    QCOMPARE(model.data(model.index(2), WallpaperModel::IdRole).toString(), QStringLiteral("epsilon"));
}

LWPE_GUI_REGISTER_TEST(TstWallpaperModel)
#include "tst_wallpaper_model.moc"
