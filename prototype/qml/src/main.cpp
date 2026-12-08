#include "backend_client.h"
#include "wallpaper_model.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QScreen>

// ============================
// Config
// ============================

namespace {

constexpr int kCardSize = 170;

}

// ============================
// Helpers
// ============================

namespace {

int thumbSizeForScreen()
{
    const QScreen *screen = QGuiApplication::primaryScreen();
    const qreal devicePixelRatio = screen ? screen->devicePixelRatio() : 1.0;
    return qRound(kCardSize * devicePixelRatio);
}

}

// ============================
// Entry point
// ============================

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    BackendClient client;
    WallpaperModel wallpapers(&client, thumbSizeForScreen());

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("backend"), &client);
    engine.rootContext()->setContextProperty(QStringLiteral("wallpapers"), &wallpapers);

    QObject::connect(&client, &BackendClient::connectedChanged, &wallpapers, [&client, &wallpapers] {
        if (client.isConnected()) {
            wallpapers.reload();
        }
    });
    if (client.isConnected()) {
        wallpapers.reload();
    }

    engine.loadFromModule(QStringLiteral("WallpaperProto"), QStringLiteral("Main"));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }
    return app.exec();
}
