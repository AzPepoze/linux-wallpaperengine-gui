#pragma once

#include "fake_backend.h"

#include "filter_model.h"
#include "i18n.h"
#include "markup_convert.h"
#include "playlist_model.h"
#include "screen_model.h"
#include "settings_store.h"
#include "sidebar_properties.h"
#include "sidebar_theme.h"
#include "wallpaper_model.h"

#include <QJsonArray>
#include <QJsonObject>
#include <QSignalSpy>

#include <memory>

// ============================
// Config
// ============================

namespace home_fixture {

constexpr int kThumbSize = 340;
constexpr int kWallpaperCount = 4;

} // namespace home_fixture

// ============================
// Helpers
// ============================

namespace home_fixture {

inline QJsonObject cannedEntry(const QString &title, const QString &type, const QJsonArray &tags, const QString &rating,
                               double installDate, bool workshop) {
    const QString folder = title.toLower();
    return QJsonObject{
        {QStringLiteral("previewPath"), QString()},
        {QStringLiteral("thumbPath"), QString()},
        {QStringLiteral("folderPath"), QStringLiteral("/canned/") + folder},
        {QStringLiteral("installDate"), installDate},
        {QStringLiteral("projectData"),
         QJsonObject{
             {QStringLiteral("title"), title},
             {QStringLiteral("type"), type},
             {QStringLiteral("tags"), tags},
             {QStringLiteral("contentrating"), rating},
             {QStringLiteral("approved"), false},
             {QStringLiteral("workshopid"), workshop ? QStringLiteral("3000000001") : QString()},
         }},
    };
}

inline QJsonObject cannedWallpapers() {
    return QJsonObject{
        {QStringLiteral("local-alpha"),
         cannedEntry(QStringLiteral("Alpha"), QStringLiteral("Scene"), QJsonArray{QStringLiteral("Nature")},
                     QStringLiteral("everyone"), 1700000100, false)},
        {QStringLiteral("local-gamma"),
         cannedEntry(QStringLiteral("Gamma"), QStringLiteral("Video"), QJsonArray{QStringLiteral("Anime")},
                     QStringLiteral("everyone"), 1700000200, false)},
        {QStringLiteral("3000000001"),
         cannedEntry(QStringLiteral("Beta"), QStringLiteral("Scene"), QJsonArray{QStringLiteral("Abstract")},
                     QStringLiteral("everyone"), 1700000300, true)},
        {QStringLiteral("local-delta"),
         cannedEntry(QStringLiteral("Delta"), QStringLiteral("Web"), QJsonArray{QStringLiteral("Retro")},
                     QStringLiteral("everyone"), 1700000400, false)},
    };
}

// Owns the fake backend and the C++ models the Home QML binds to.
class HomeFixture {
  public:
    bool load(const QJsonObject &wallpapers = cannedWallpapers()) {
        if (!m_backend.start()) {
            return false;
        }
        m_wallpapers = std::make_unique<WallpaperModel>(&m_backend.client(), kThumbSize);
        m_library = std::make_unique<FilterModel>(&m_backend.client());
        m_library->setSourceModel(m_wallpapers.get());
        m_screens = std::make_unique<ScreenModel>(&m_backend.client());
        m_playlists = std::make_unique<PlaylistModel>(&m_backend.client());
        m_properties = std::make_unique<WallpaperPropertyModel>(&m_backend.client());
        m_settings = std::make_unique<SettingsStore>(&m_backend.client());
        m_i18n = std::make_unique<I18n>();

        // Stays in its initial loading state (no reload): lets QML tests see the skeleton.
        m_loadingWallpapers = std::make_unique<WallpaperModel>(&m_backend.client(), kThumbSize);
        m_loadingLibrary = std::make_unique<FilterModel>(&m_backend.client());
        m_loadingLibrary->setSourceModel(m_loadingWallpapers.get());

        m_wallpapers->reload();
        m_backend.reply(m_backend.nextRequest(), QJsonObject{{QStringLiteral("wallpapers"), wallpapers},
                                                             {QStringLiteral("workshopPathValid"), true},
                                                             {QStringLiteral("wallpaperEnginePathValid"), true}});
        const int expected = wallpapers.size();
        return QTest::qWaitFor([this, expected] { return m_wallpapers->count() == expected; }, fake_backend::kWaitMs);
    }

    bool failPlaylistsReload() {
        QSignalSpy changed(m_playlists.get(), &PlaylistModel::playlistsChanged);
        m_playlists->reload();
        m_backend.replyError(m_backend.nextRequest(), QStringLiteral("Wallpaper Engine configuration not found"));
        return changed.wait(fake_backend::kWaitMs);
    }

    WallpaperModel *wallpapers() const { return m_wallpapers.get(); }
    FilterModel *library() const { return m_library.get(); }
    WallpaperModel *loadingWallpapers() const { return m_loadingWallpapers.get(); }
    FilterModel *loadingLibrary() const { return m_loadingLibrary.get(); }
    ScreenModel *screens() const { return m_screens.get(); }
    PlaylistModel *playlists() const { return m_playlists.get(); }
    SettingsStore *settings() const { return m_settings.get(); }
    I18n *i18n() const { return m_i18n.get(); }
    SidebarThemeProvider *themes() { return &m_themes; }
    MarkupConverter *markup() { return &m_markup; }
    WallpaperPropertyModel *properties() const { return m_properties.get(); }

  private:
    FakeBackend m_backend;
    std::unique_ptr<WallpaperModel> m_wallpapers;
    std::unique_ptr<FilterModel> m_library;
    std::unique_ptr<WallpaperModel> m_loadingWallpapers;
    std::unique_ptr<FilterModel> m_loadingLibrary;
    std::unique_ptr<ScreenModel> m_screens;
    std::unique_ptr<PlaylistModel> m_playlists;
    std::unique_ptr<WallpaperPropertyModel> m_properties;
    std::unique_ptr<SettingsStore> m_settings;
    std::unique_ptr<I18n> m_i18n;
    SidebarThemeProvider m_themes;
    MarkupConverter m_markup;
};

} // namespace home_fixture
