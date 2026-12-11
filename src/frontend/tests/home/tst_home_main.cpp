#include "home_fixture.h"
#include "../delayed_image_server.h"

#include <QFile>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTemporaryDir>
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
        if (!m_server.isListening()) {
            if (!m_server.listen()) {
                qFatal("Delayed image server failed to listen");
            }
            const QString localPath = m_tempDir.filePath(QStringLiteral("local-preview.png"));
            QFile file(localPath);
            if (!file.open(QIODevice::WriteOnly) || file.write(delayed_image_server::solidPngBytes(Qt::darkCyan)) < 0) {
                qFatal("Local preview fixture failed to write");
            }
            m_localPreviewUrl = QUrl::fromLocalFile(localPath).toString();
        }
        QQmlContext *context = engine->rootContext();
        context->setContextProperty(QStringLiteral("ctxDelayedPreviewBaseUrl"), m_server.baseUrl());
        context->setContextProperty(QStringLiteral("ctxLocalPreviewUrl"), m_localPreviewUrl);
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
    delayed_image_server::DelayedImageServer m_server{delayed_image_server::solidPngBytes(Qt::darkCyan)};
    QTemporaryDir m_tempDir;
    QString m_localPreviewUrl;
};

QUICK_TEST_MAIN_WITH_SETUP(lwpe_gui_home, HomeQmlSetup)

#include "tst_home_main.moc"
