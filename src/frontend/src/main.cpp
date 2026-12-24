#include "app_services.h"
#include "backend_client.h"
#include "logger.h"
#include "network_factory.h"
#include "SteamworksService.h"

#include <QCoreApplication>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlEngine>
#include <QString>
#include <memory>

// ============================
// Config
// ============================

namespace {

constexpr char kModuleUri[] = "LwpeGui.App";
constexpr char kRootComponent[] = "Main";
constexpr char kDesktopFileName[] = "io.github.AzPepoze.linux-wallpaperengine-gui";
constexpr char kWindowIcon[] = ":/icons/io.github.AzPepoze.linux-wallpaperengine-gui.png";

} // namespace

// ============================
// Helpers
// ============================

// The app uses no file selectors; Qt's selector interceptor would otherwise run QFileInfo::exists on the GUI thread for
// every image URL.
void dropUrlInterceptors(QQmlEngine &engine) {
    for (auto *interceptor : engine.urlInterceptors()) {
        engine.removeUrlInterceptor(interceptor);
    }
}

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    Logger::install();
    QCoreApplication::setOrganizationName(QStringLiteral("linux-wallpaperengine-gui"));
    QCoreApplication::setApplicationName(QStringLiteral("linux-wallpaperengine-gui-qt"));
    QCoreApplication::setApplicationVersion(QStringLiteral(LWPE_GUI_APP_VERSION));
    QGuiApplication app(argc, argv);
    QGuiApplication::setDesktopFileName(QLatin1String(kDesktopFileName));
    app.setWindowIcon(QIcon(QLatin1String(kWindowIcon)));

    AppServices services(BackendClient::defaultSocketPath(), std::make_unique<lwpe_gui::steam::SteamworksService>());

    NetworkFactory networkFactory;
    QQmlApplicationEngine engine;
    dropUrlInterceptors(engine);
    engine.setNetworkAccessManagerFactory(&networkFactory);
    services.registerSingletons(&engine);
    engine.loadFromModule(QString::fromLatin1(kModuleUri), QString::fromLatin1(kRootComponent));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }
    return app.exec();
}
