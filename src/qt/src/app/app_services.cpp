#include "app_services.h"

#include "SteamService.h"
#include "log_categories.h"

#include <QQmlEngine>

// ============================
// Config
// ============================

namespace {

constexpr char kModuleUri[] = "Wpe.App";
constexpr int kModuleMajor = 1;
constexpr int kModuleMinor = 0;

} // namespace

// ============================
// Helpers
// ============================

namespace {

void registerSingleton(const char *name, QObject *instance) {
    qmlRegisterSingletonInstance(kModuleUri, kModuleMajor, kModuleMinor, name, instance);
}

} // namespace

// ============================
// Main logic
// ============================

AppServices::AppServices(const QString &socketPath, int thumbSize, std::unique_ptr<wpe::steam::SteamService> steam)
    : m_client(socketPath),
      m_wallpapers(&m_client, thumbSize),
      m_library(&m_client),
      m_workshopFilters(&m_client, FilterModel::Scope::Workshop),
      m_screens(&m_client),
      m_playlists(&m_client),
      m_properties(&m_client),
      m_settings(&m_client),
      m_logs(&m_client),
      m_logFilter(&m_logs),
      m_steam(std::move(steam)) {
    m_library.setSourceModel(&m_wallpapers);
    m_workshopFilters.setSourceModel(&m_wallpapers);

    QObject::connect(&m_client, &BackendClient::connectedChanged, &m_settings, [this] { handleConnectedChanged(); });
    QObject::connect(&m_settings, &SettingsStore::loaded, &m_settings, [this] { applyLanguage(); });
    QObject::connect(&m_settings, &SettingsStore::languageChanged, &m_settings, [this] { applyLanguage(); });
    QObject::connect(&m_folderWatcher, &WallpaperFolderWatcher::changed, &m_wallpapers,
                     [this] { m_wallpapers.reload(); });
    if (m_steam) {
        QObject::connect(m_steam.get(), &wpe::steam::SteamService::killWallpaperRequested, &m_client,
                         [this](const QString &fileId) {
                             const QJsonObject params{{QStringLiteral("folderName"), fileId}};
                             m_client.call(QStringLiteral("kill-wallpaper"), params,
                                           [fileId](QJsonValue, QString error) {
                                               if (!error.isEmpty()) {
                                                   qCWarning(lcBackend) << "Cannot kill wallpaper" << fileId << ":"
                                                                        << error;
                                               }
                                           });
                         });
    }
    applyLanguage();
    handleConnectedChanged();
}

AppServices::~AppServices() = default;

void AppServices::registerSingletons(QJSEngine *engine) {
    registerSingleton("Backend", &m_client);
    registerSingleton("Wallpapers", &m_wallpapers);
    registerSingleton("FilterModel", &m_library);
    registerSingleton("WorkshopFilterModel", &m_workshopFilters);
    registerSingleton("ScreenModel", &m_screens);
    registerSingleton("PlaylistModel", &m_playlists);
    registerSingleton("SidebarThemeProvider", &m_sidebarThemes);
    registerSingleton("MarkupConverter", &m_markup);
    registerSingleton("WallpaperPropertyModel", &m_properties);
    registerSingleton("SettingsStore", &m_settings);
    registerSingleton("I18n", &m_i18n);
    registerSingleton("ThemeEngine", &m_theme);
    registerSingleton("DesktopActions", &m_desktop);
    registerSingleton("LogModel", &m_logs);
    registerSingleton("LogFilterModel", &m_logFilter);
    registerSingleton("WorkshopModel", &m_workshop);
    registerSingleton("SteamService", m_steam.get());
    m_client.setScriptEngine(engine);
}

BackendClient &AppServices::client() {
    return m_client;
}

void AppServices::handleConnectedChanged() {
    if (m_client.isConnected()) {
        loadBackendState();
    }
}

void AppServices::applyLanguage() {
    m_i18n.applyPreferred(m_settings.language());
}

void AppServices::loadBackendState() {
    m_settings.load();
    m_wallpapers.reload();
    m_client.call(QStringLiteral("get-wallpaper-base-path"), {}, [this](QJsonValue result, QString error) {
        if (error.isEmpty()) {
            m_folderWatcher.setPath(result.toString());
        }
    });
    m_library.load();
    m_playlists.reload();
    m_playlists.refreshStatus();
    m_screens.refresh();
}
