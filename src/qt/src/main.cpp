#include "backend_client.h"
#include "desktop_actions.h"
#include "i18n.h"
#include "logger.h"
#include "network_factory.h"
#include "settings_store.h"
#include "theme_engine.h"
#include "wallpaper_model.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlEngine>
#include <QScreen>

// ============================
// Config
// ============================

namespace {

constexpr char kModuleUri[] = "Wpe.App";
constexpr int kModuleMajor = 1;
constexpr int kModuleMinor = 0;
constexpr char kRootComponent[] = "Main";
constexpr int kCardSize = 170;

} // namespace

// ============================
// Helpers
// ============================

namespace {

int thumbSizeForScreen() {
    const QScreen *screen = QGuiApplication::primaryScreen();
    const qreal devicePixelRatio = screen ? screen->devicePixelRatio() : 1.0;
    return qRound(kCardSize * devicePixelRatio);
}

void registerSingleton(const char *name, QObject *instance) {
    qmlRegisterSingletonInstance(kModuleUri, kModuleMajor, kModuleMinor, name, instance);
}

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    Logger::install();
    QGuiApplication app(argc, argv);

    BackendClient client;
    WallpaperModel wallpapers(&client, thumbSizeForScreen());
    SettingsStore settings(&client);
    I18n i18n;
    ThemeEngine theme;
    DesktopActions desktop;
    NetworkFactory networkFactory;

    registerSingleton("Backend", &client);
    registerSingleton("Wallpapers", &wallpapers);
    registerSingleton("SettingsStore", &settings);
    registerSingleton("I18n", &i18n);
    registerSingleton("ThemeEngine", &theme);
    registerSingleton("DesktopActions", &desktop);

    QObject::connect(&client, &BackendClient::connectedChanged, &app, [&client, &wallpapers, &settings] {
        if (client.isConnected()) {
            settings.load();
            wallpapers.reload();
        }
    });
    QObject::connect(&settings, &SettingsStore::languageChanged, &app,
                     [&settings, &i18n] { i18n.applyPreferred(settings.language()); });
    if (client.isConnected()) {
        settings.load();
        wallpapers.reload();
    }

    QQmlApplicationEngine engine;
    engine.setNetworkAccessManagerFactory(&networkFactory);
    engine.loadFromModule(QString::fromLatin1(kModuleUri), QString::fromLatin1(kRootComponent));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }
    return app.exec();
}
