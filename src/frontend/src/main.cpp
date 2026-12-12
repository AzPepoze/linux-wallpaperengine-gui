#include "app_services.h"
#include "backend_client.h"
#include "logger.h"
#include "network_factory.h"
#include "SteamworksService.h"

#include <QCoreApplication>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QString>
#include <memory>

// ============================
// Config
// ============================

namespace {

constexpr char kModuleUri[] = "LwpeGui.App";
constexpr char kRootComponent[] = "Main";

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    Logger::install();
    QCoreApplication::setOrganizationName(QStringLiteral("linux-wallpaperengine-gui"));
    QCoreApplication::setApplicationName(QStringLiteral("linux-wallpaperengine-gui-qt"));
    QCoreApplication::setApplicationVersion(QStringLiteral(LWPE_GUI_APP_VERSION));
    QGuiApplication app(argc, argv);

    AppServices services(BackendClient::defaultSocketPath(), std::make_unique<lwpe_gui::steam::SteamworksService>());

    NetworkFactory networkFactory;
    QQmlApplicationEngine engine;
    engine.setNetworkAccessManagerFactory(&networkFactory);
    services.registerSingletons(&engine);
    engine.loadFromModule(QString::fromLatin1(kModuleUri), QString::fromLatin1(kRootComponent));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }
    return app.exec();
}
