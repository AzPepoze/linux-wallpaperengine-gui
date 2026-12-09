#include "home_fixture.h"

#include <QQmlContext>
#include <QQmlEngine>
#include <QtQuickTest>

// ============================
// Helpers
// ============================

namespace {

home_fixture::HomeFixture &fixture() {
    static home_fixture::HomeFixture instance;
    return instance;
}

} // namespace

// ============================
// Entry point
// ============================

class HomeQmlSetup : public QObject {
    Q_OBJECT

  public slots:
    void qmlEngineAvailable(QQmlEngine *engine) {
        if (!m_loaded) {
            if (!fixture().load()) {
                qFatal("Home fixture failed to load canned wallpapers");
            }
            if (!fixture().failPlaylistsReload()) {
                qFatal("Home fixture failed to load missing Wallpaper Engine config");
            }
            m_loaded = true;
        }
        QQmlContext *context = engine->rootContext();
        context->setContextProperty(QStringLiteral("ctxI18n"), fixture().i18n());
        context->setContextProperty(QStringLiteral("ctxSettings"), fixture().settings());
        context->setContextProperty(QStringLiteral("ctxWallpapers"), fixture().wallpapers());
        context->setContextProperty(QStringLiteral("ctxLibrary"), fixture().library());
        context->setContextProperty(QStringLiteral("ctxLoadingWallpapers"), fixture().loadingWallpapers());
        context->setContextProperty(QStringLiteral("ctxLoadingLibrary"), fixture().loadingLibrary());
        context->setContextProperty(QStringLiteral("ctxScreens"), fixture().screens());
        context->setContextProperty(QStringLiteral("ctxPlaylists"), fixture().playlists());
        context->setContextProperty(QStringLiteral("ctxThemes"), fixture().themes());
        context->setContextProperty(QStringLiteral("ctxMarkup"), fixture().markup());
        context->setContextProperty(QStringLiteral("ctxProps"), fixture().properties());
    }

  private:
    bool m_loaded = false;
};

QUICK_TEST_MAIN_WITH_SETUP(wpe_home, HomeQmlSetup)

#include "tst_home_main.moc"
