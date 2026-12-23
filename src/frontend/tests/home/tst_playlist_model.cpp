#include "fake_backend.h"
#include "playlist_model.h"

#include <QJsonArray>
#include <QSignalSpy>
#include "../test_main.h"

// ============================
// Helpers
// ============================

namespace {

QJsonObject playlistsReply(const QJsonArray &playlists) {
    return QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("playlists"), playlists}};
}

QJsonObject calmPlaylist(const QJsonArray &items) {
    return QJsonObject{{QStringLiteral("name"), QStringLiteral("Calm")}, {QStringLiteral("items"), items}};
}

QJsonObject paramsOf(const QJsonObject &request) {
    return request.value(QStringLiteral("params")).toObject();
}

} // namespace

// ============================
// Tests
// ============================

class TstPlaylistModel : public QObject {
    Q_OBJECT

  private slots:
    void reloadParsesPlaylists();
    void missingWeConfigLeavesPlaylistsEmpty();
    void missingWeConfigDoesNotRetryWithinCooldown();
    void configMissingTracksLastFetch();
    void successfulMutationRefetchesAfterMissingWeConfig();
    void createReloadsAfterSuccess();
    void toggleAddsWallpaperWhenAbsent();
    void toggleRemovesWallpaperWhenPresent();
    void toggleResolvesBaseWhenFolderPathMissing();
    void startUsesGlobalScreenInCloneMode();
    void wallpaperIdFromItemReadsEachRoot();
};

void TstPlaylistModel::reloadParsesPlaylists() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());

    model.reload();
    const QJsonObject request = backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("get-playlists"));
    backend.reply(request, playlistsReply(QJsonArray{calmPlaylist(QJsonArray{QStringLiteral("Z:/a/x.pkg")})}));

    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1; }, fake_backend::kWaitMs));
    QCOMPARE(model.data(model.index(0), PlaylistModel::NameRole).toString(), QStringLiteral("Calm"));
    QCOMPARE(model.data(model.index(0), PlaylistModel::CountRole).toInt(), 1);
}

void TstPlaylistModel::missingWeConfigLeavesPlaylistsEmpty() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());

    QSignalSpy changed(&model, &PlaylistModel::playlistsChanged);
    model.reload();
    backend.replyError(backend.nextRequest(), QStringLiteral("Wallpaper Engine configuration not found"));

    QVERIFY(changed.wait(fake_backend::kWaitMs));
    QCOMPARE(model.count(), 0);
}

void TstPlaylistModel::missingWeConfigDoesNotRetryWithinCooldown() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());

    QSignalSpy changed(&model, &PlaylistModel::playlistsChanged);
    model.reload();
    backend.replyError(backend.nextRequest(),
                       QStringLiteral("Wallpaper Engine configuration not found. Please run Wallpaper Engine at "
                                      "least once to initialize it"));
    QVERIFY(changed.wait(fake_backend::kWaitMs));

    model.reload();
    QVERIFY(!backend.hasRequest(300));
}

void TstPlaylistModel::configMissingTracksLastFetch() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());
    QSignalSpy missingChanged(&model, &PlaylistModel::configMissingChanged);
    QVERIFY(!model.configMissing());

    model.reload();
    backend.replyError(backend.nextRequest(), QStringLiteral("Wallpaper Engine configuration not found"));
    QVERIFY(missingChanged.wait(fake_backend::kWaitMs));
    QVERIFY(model.configMissing());

    model.create(QStringLiteral("New"));
    backend.reply(backend.nextRequest(), QJsonObject{{QStringLiteral("success"), true}});
    backend.reply(backend.nextRequest(), playlistsReply(QJsonArray{}));
    QVERIFY(QTest::qWaitFor([&] { return !model.configMissing(); }, fake_backend::kWaitMs));
    QCOMPARE(missingChanged.count(), 2);
}

void TstPlaylistModel::successfulMutationRefetchesAfterMissingWeConfig() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());

    QSignalSpy changed(&model, &PlaylistModel::playlistsChanged);
    model.reload();
    backend.replyError(backend.nextRequest(), QStringLiteral("Wallpaper Engine configuration not found"));
    QVERIFY(changed.wait(fake_backend::kWaitMs));

    model.create(QStringLiteral("New"));
    const QJsonObject createRequest = backend.nextRequest();
    QCOMPARE(createRequest.value(QStringLiteral("method")).toString(), QStringLiteral("create-playlist"));
    backend.reply(createRequest, QJsonObject{{QStringLiteral("success"), true}});

    const QJsonObject listRequest = backend.nextRequest();
    QCOMPARE(listRequest.value(QStringLiteral("method")).toString(), QStringLiteral("get-playlists"));
    backend.reply(listRequest, playlistsReply(QJsonArray{calmPlaylist(QJsonArray{})}));
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1; }, fake_backend::kWaitMs));

    model.reload();
    QVERIFY(backend.hasRequest());
    QCOMPARE(backend.nextRequest().value(QStringLiteral("method")).toString(), QStringLiteral("get-playlists"));
}

void TstPlaylistModel::createReloadsAfterSuccess() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());

    model.create(QStringLiteral("New"));
    const QJsonObject request = backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("create-playlist"));
    QCOMPARE(paramsOf(request).value(QStringLiteral("name")).toString(), QStringLiteral("New"));
    backend.reply(request, QJsonObject{{QStringLiteral("success"), true}});

    QCOMPARE(backend.nextRequest().value(QStringLiteral("method")).toString(), QStringLiteral("get-playlists"));
}

void TstPlaylistModel::toggleAddsWallpaperWhenAbsent() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());
    model.reload();
    backend.reply(backend.nextRequest(), playlistsReply(QJsonArray{calmPlaylist({})}));
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1; }, fake_backend::kWaitMs));

    model.toggleWallpaper(QStringLiteral("Calm"), QStringLiteral("abc"), QStringLiteral("/base/abc"),
                          QStringLiteral("scene.json"));
    const QJsonObject request = backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("update-playlist-wallpapers"));
    QCOMPARE(paramsOf(request).value(QStringLiteral("name")).toString(), QStringLiteral("Calm"));
    QCOMPARE(paramsOf(request).value(QStringLiteral("items")).toArray(),
             QJsonArray{QStringLiteral("Z:/base/abc/scene.pkg")});
}

void TstPlaylistModel::toggleRemovesWallpaperWhenPresent() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());
    model.reload();
    backend.reply(backend.nextRequest(),
                  playlistsReply(QJsonArray{calmPlaylist(
                      QJsonArray{QStringLiteral("Z:/base/abc/scene.pkg"), QStringLiteral("Z:/base/keep/video.mp4")})}));
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1; }, fake_backend::kWaitMs));

    model.toggleWallpaper(QStringLiteral("Calm"), QStringLiteral("abc"), QStringLiteral("/base/abc"),
                          QStringLiteral("scene.json"));
    const QJsonObject request = backend.nextRequest();
    QCOMPARE(paramsOf(request).value(QStringLiteral("items")).toArray(),
             QJsonArray{QStringLiteral("Z:/base/keep/video.mp4")});
}

void TstPlaylistModel::toggleResolvesBaseWhenFolderPathMissing() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());
    model.reload();
    backend.reply(backend.nextRequest(), playlistsReply(QJsonArray{calmPlaylist({})}));
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1; }, fake_backend::kWaitMs));

    model.toggleWallpaper(QStringLiteral("Calm"), QStringLiteral("abc"), QString(), QStringLiteral("video.mp4"));
    const QJsonObject baseRequest = backend.nextRequest();
    QCOMPARE(baseRequest.value(QStringLiteral("method")).toString(), QStringLiteral("get-wallpaper-base-path"));
    backend.reply(baseRequest, QStringLiteral("/base/"));

    const QJsonObject request = backend.nextRequest();
    QCOMPARE(paramsOf(request).value(QStringLiteral("items")).toArray(),
             QJsonArray{QStringLiteral("Z:/base/abc/video.mp4")});
}

void TstPlaylistModel::startUsesGlobalScreenInCloneMode() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());

    model.start(QStringLiteral("Calm"), 5, true, QStringLiteral("DP-1"));
    const QJsonObject request = backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("start-playlist"));
    QCOMPARE(paramsOf(request).value(QStringLiteral("intervalMinutes")).toInt(), 5);
    QCOMPARE(paramsOf(request).value(QStringLiteral("screenName")).toString(), QStringLiteral("Global"));
}

void TstPlaylistModel::wallpaperIdFromItemReadsEachRoot() {
    FakeBackend backend;
    QVERIFY(backend.start());
    PlaylistModel model(&backend.client());

    QCOMPARE(model.wallpaperIdFromItem(QStringLiteral("Z:/data/walls/My Wall/scene.pkg")), QStringLiteral("My Wall"));
    QCOMPARE(model.wallpaperIdFromItem(QStringLiteral("Z:/steam/steamapps/workshop/content/431960/123/scene.pkg")),
             QStringLiteral("123"));
    QCOMPARE(model.wallpaperIdFromItem(QStringLiteral("Z:/WE/projects/defaultprojects/abc/scene.pkg")),
             QStringLiteral("abc"));
    QCOMPARE(model.wallpaperIdFromItem(QStringLiteral("Z:/WE/projects/myprojects/def/scene.pkg")),
             QStringLiteral("def"));
    QCOMPARE(model.wallpaperIdFromItem(QStringLiteral("Z:\\data\\walls\\My Wall\\scene.pkg")),
             QStringLiteral("My Wall"));
    QCOMPARE(model.wallpaperIdFromItem(QStringLiteral("Z:\\steam\\content\\431960\\123\\scene.pkg")),
             QStringLiteral("123"));
    QCOMPARE(model.wallpaperIdFromItem(QStringLiteral("scene.pkg")), QString());
}

LWPE_GUI_REGISTER_TEST(TstPlaylistModel)
#include "tst_playlist_model.moc"
