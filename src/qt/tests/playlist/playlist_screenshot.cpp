#include "qml_fixture.h"

#include <QGuiApplication>
#include <QImage>
#include <QJsonArray>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QTest>

// ============================
// Config
// ============================

namespace {

constexpr int kWidth = 1200;
constexpr int kHeight = 420;
constexpr int kSettleMs = 500;
constexpr char kDefaultOutput[] = "playlist.png";
constexpr char kPlaylistName[] = "Calm";

const char kRootQml[] = R"(
import QtQuick
import QtQuick.Window
import Wpe.Theme
import Wpe.Features.Playlist

Window {
    width: %1
    height: %2
    visible: true
    color: Theme.bgApp

    PlaylistManager {
        anchors.fill: parent
        anchors.margins: 20
        i18n: ctxI18n
        playlists: ctxPlaylists
        settings: ctxSettings
        screens: ctxScreens
        wallpapers: ctxWallpapers
        selectedFolder: "local-alpha"
    }
}
)";

} // namespace

// ============================
// Helpers
// ============================

namespace {

void answerPlaylists(FakeBackend &backend, PlaylistModel &playlists) {
    playlists.reload();
    const QJsonObject list = backend.nextRequest();
    const QJsonArray items{
        QStringLiteral("Z:/steam/steamapps/workshop/content/431960/local-alpha/scene.pkg"),
        QStringLiteral("Z:/steam/steamapps/workshop/content/431960/3000000001/scene.pkg"),
        QStringLiteral("Z:/steam/steamapps/workshop/content/431960/local-gamma/scene.pkg"),
    };
    backend.reply(list, QJsonObject{{QStringLiteral("success"), true},
                                    {QStringLiteral("playlists"),
                                     QJsonArray{QJsonObject{{QStringLiteral("name"), QString::fromLatin1(kPlaylistName)},
                                                            {QStringLiteral("items"), items},
                                                            {QStringLiteral("settings"),
                                                             QJsonObject{{QStringLiteral("delay"), 300}}}}}}});
}

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    const QString output = argc > 1 ? QString::fromLocal8Bit(argv[1]) : QString::fromLatin1(kDefaultOutput);

    QmlFixture fixture;
    if (!fixture.load()) {
        return 1;
    }
    answerPlaylists(fixture.backend(), *fixture.playlists());
    QTest::qWait(kSettleMs);
    fixture.settings()->setValue(QStringLiteral("playlist"), QString::fromLatin1(kPlaylistName));

    QQmlApplicationEngine engine;
    QQmlContext *context = engine.rootContext();
    context->setContextProperty(QStringLiteral("ctxI18n"), fixture.i18n());
    context->setContextProperty(QStringLiteral("ctxSettings"), fixture.settings());
    context->setContextProperty(QStringLiteral("ctxWallpapers"), fixture.wallpapers());
    context->setContextProperty(QStringLiteral("ctxScreens"), fixture.screens());
    context->setContextProperty(QStringLiteral("ctxPlaylists"), fixture.playlists());

    const QString source = QString::fromLatin1(kRootQml).arg(kWidth).arg(kHeight);
    engine.loadData(source.toUtf8(), QUrl(QStringLiteral("file:///playlist_screenshot/Root.qml")));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    if (!window) {
        return 1;
    }
    QTest::qWait(kSettleMs);
    const QImage frame = window->grabWindow();
    return frame.save(output) ? 0 : 1;
}
