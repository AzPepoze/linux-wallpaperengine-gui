#include "filter_env.h"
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

class FilterQmlSetup : public QObject {
    Q_OBJECT

  public slots:
    void applicationAvailable() {
        filter_env::isolateSettings();
        filter_env::registerAppModule();
    }

    void qmlEngineAvailable(QQmlEngine *engine) {
        if (!fixture().load()) {
            qFatal("Filter fixture failed to load canned wallpapers");
        }
        QQmlContext *context = engine->rootContext();
        context->setContextProperty(QStringLiteral("ctxI18n"), fixture().i18n());
        context->setContextProperty(QStringLiteral("ctxLibrary"), fixture().library());
    }
};

QUICK_TEST_MAIN_WITH_SETUP(lwpe_gui_filter, FilterQmlSetup)

#include "tst_filter_main.moc"
