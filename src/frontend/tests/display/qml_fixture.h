#pragma once

#include "home_fixture.h"
#include "request_probe.h"

#include "i18n.h"
#include "playlist_model.h"
#include "screen_model.h"
#include "settings_store.h"
#include "wallpaper_model.h"

#include <QJsonObject>
#include <QObject>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTest>

#include <memory>

// ============================
// Main logic
// ============================

class QmlFixture {
  public:
    // Out of line so moc translation units cannot emit a stale inline copy after a model layout change.
    bool load();

    FakeBackend &backend() { return m_backend; }
    RequestProbe *probe() const { return m_probe.get(); }
    WallpaperModel *wallpapers() const { return m_wallpapers.get(); }
    ScreenModel *screens() const { return m_screens.get(); }
    PlaylistModel *playlists() const { return m_playlists.get(); }
    SettingsStore *settings() const { return m_settings.get(); }
    I18n *i18n() const { return m_i18n.get(); }

  private:
    FakeBackend m_backend;
    std::unique_ptr<RequestProbe> m_probe;
    std::unique_ptr<WallpaperModel> m_wallpapers;
    std::unique_ptr<ScreenModel> m_screens;
    std::unique_ptr<PlaylistModel> m_playlists;
    std::unique_ptr<SettingsStore> m_settings;
    std::unique_ptr<I18n> m_i18n;
};

// ============================
// Helpers
// ============================

inline QmlFixture &sharedFixture() {
    static QmlFixture instance;
    return instance;
}

class QmlTestSetup : public QObject {
    Q_OBJECT

  public slots:
    void qmlEngineAvailable(QQmlEngine *engine);
};
