#pragma once

#include "backend_client.h"
#include "desktop_actions.h"
#include "filter_model.h"
#include "i18n.h"
#include "log_model.h"
#include "markup_convert.h"
#include "playlist_model.h"
#include "screen_model.h"
#include "settings_store.h"
#include "sidebar_properties.h"
#include "sidebar_theme.h"
#include "theme_engine.h"
#include "wallpaper_folder_watcher.h"
#include "wallpaper_model.h"
#include "workshop_model.h"

#include <QJSEngine>

#include <memory>

namespace lwpe_gui::steam {
class SteamService;
}

// Owns every C++ object the QML views bind to and exposes them as LwpeGui.App singletons.
class AppServices {
  public:
    AppServices(const QString &socketPath, int thumbSize, std::unique_ptr<lwpe_gui::steam::SteamService> steam);
    AppServices(const AppServices &) = delete;
    AppServices &operator=(const AppServices &) = delete;
    ~AppServices();

    void registerSingletons(QJSEngine *engine);

    BackendClient &client();

  private:
    void handleConnectedChanged();
    void loadBackendState();
    void applyLanguage();

    BackendClient m_client;
    WallpaperModel m_wallpapers;
    FilterModel m_library;
    FilterModel m_workshopFilters;
    ScreenModel m_screens;
    PlaylistModel m_playlists;
    SidebarThemeProvider m_sidebarThemes;
    MarkupConverter m_markup;
    WallpaperPropertyModel m_properties;
    SettingsStore m_settings;
    I18n m_i18n;
    ThemeEngine m_theme;
    DesktopActions m_desktop;
    LogModel m_logs;
    LogFilterModel m_logFilter;
    WorkshopModel m_workshop;
    WallpaperFolderWatcher m_folderWatcher;
    std::unique_ptr<lwpe_gui::steam::SteamService> m_steam;
};
