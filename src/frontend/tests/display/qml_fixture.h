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
    bool load() {
        if (!m_backend.start()) {
            return false;
        }
        m_probe = std::make_unique<RequestProbe>(&m_backend);
        m_wallpapers = std::make_unique<WallpaperModel>(&m_backend.client(), home_fixture::kThumbSize);
        m_screens = std::make_unique<ScreenModel>(&m_backend.client());
        m_playlists = std::make_unique<PlaylistModel>(&m_backend.client());
        m_settings = std::make_unique<SettingsStore>(&m_backend.client());
        m_i18n = std::make_unique<I18n>();

        m_wallpapers->reload();
        m_backend.reply(m_backend.nextRequest(),
                        QJsonObject{{QStringLiteral("wallpapers"), home_fixture::cannedWallpapers()},
                                    {QStringLiteral("workshopPathValid"), true},
                                    {QStringLiteral("wallpaperEnginePathValid"), true}});
        return QTest::qWaitFor([this] { return m_wallpapers->count() == home_fixture::kWallpaperCount; },
                               fake_backend::kWaitMs);
    }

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
    void qmlEngineAvailable(QQmlEngine *engine) {
        QmlFixture &fixture = sharedFixture();
        if (!fixture.load()) {
            qFatal("QML fixture failed to start the fake backend");
        }
        QQmlContext *context = engine->rootContext();
        context->setContextProperty(QStringLiteral("ctxI18n"), fixture.i18n());
        context->setContextProperty(QStringLiteral("ctxSettings"), fixture.settings());
        context->setContextProperty(QStringLiteral("ctxWallpapers"), fixture.wallpapers());
        context->setContextProperty(QStringLiteral("ctxScreens"), fixture.screens());
        context->setContextProperty(QStringLiteral("ctxPlaylists"), fixture.playlists());
        context->setContextProperty(QStringLiteral("ctxProbe"), fixture.probe());
    }
};
