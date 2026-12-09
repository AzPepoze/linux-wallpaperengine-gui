#include "qml_fixture.h"

// ============================
// Main logic
// ============================

bool QmlFixture::load() {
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

void QmlTestSetup::qmlEngineAvailable(QQmlEngine *engine) {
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
