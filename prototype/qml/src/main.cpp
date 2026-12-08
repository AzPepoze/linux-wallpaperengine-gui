#include "backend_client.h"
#include "wallpaper_model.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>

// ============================
// Entry point
// ============================

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    BackendClient client;
    WallpaperModel wallpapers(&client);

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
