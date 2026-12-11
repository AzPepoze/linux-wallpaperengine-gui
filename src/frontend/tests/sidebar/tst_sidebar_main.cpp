#include "fake_backend.h"
#include "i18n.h"
#include "markup_convert.h"
#include "screen_model.h"
#include "sidebar_properties.h"
#include "sidebar_theme.h"

#include <QJSValue>
#include <QQmlContext>
#include <QQmlEngine>
#include <QtQuickTest>

// ============================
// Helpers
// ============================

namespace {

// Lets QML read and answer the fake backend requests in order.
class BackendProbe : public QObject {
    Q_OBJECT

  public:
    explicit BackendProbe(FakeBackend *backend, QObject *parent = nullptr) : QObject(parent), m_backend(backend) {}

    Q_INVOKABLE QVariantMap next() { return m_backend->nextRequest().toVariantMap(); }

    Q_INVOKABLE void reply(const QVariantMap &request, const QJSValue &result) {
        m_backend->reply(QJsonObject::fromVariantMap(request), QJsonValue::fromVariant(result.toVariant()));
    }

  private:
    FakeBackend *m_backend;
};

// Owns the fake backend and the models the sidebar QML binds to.
class SidebarFixture {
  public:
    bool load() {
        if (!m_backend.start()) {
            return false;
        }
        m_probe = std::make_unique<BackendProbe>(&m_backend);
        m_screens = std::make_unique<ScreenModel>(&m_backend.client());
        m_properties = std::make_unique<WallpaperPropertyModel>(&m_backend.client());
        m_i18n = std::make_unique<I18n>();
        return true;
    }

    BackendProbe *probe() const { return m_probe.get(); }
    ScreenModel *screens() const { return m_screens.get(); }
    WallpaperPropertyModel *properties() const { return m_properties.get(); }
    I18n *i18n() const { return m_i18n.get(); }
    SidebarThemeProvider *themes() { return &m_themes; }
    MarkupConverter *markup() { return &m_markup; }

  private:
    FakeBackend m_backend;
    std::unique_ptr<BackendProbe> m_probe;
    std::unique_ptr<ScreenModel> m_screens;
    std::unique_ptr<WallpaperPropertyModel> m_properties;
    std::unique_ptr<I18n> m_i18n;
    SidebarThemeProvider m_themes;
    MarkupConverter m_markup;
};

SidebarFixture &fixture() {
    static SidebarFixture instance;
    return instance;
}

} // namespace

// ============================
// Entry point
// ============================

class SidebarQmlSetup : public QObject {
    Q_OBJECT

  public slots:
    void qmlEngineAvailable(QQmlEngine *engine) {
        if (!fixture().load()) {
            qFatal("Sidebar fixture failed to start the fake backend");
        }
        QQmlContext *context = engine->rootContext();
        context->setContextProperty(QStringLiteral("ctxI18n"), fixture().i18n());
        context->setContextProperty(QStringLiteral("ctxScreens"), fixture().screens());
        context->setContextProperty(QStringLiteral("ctxProps"), fixture().properties());
        context->setContextProperty(QStringLiteral("ctxThemes"), fixture().themes());
        context->setContextProperty(QStringLiteral("ctxMarkup"), fixture().markup());
        context->setContextProperty(QStringLiteral("ctxProbe"), fixture().probe());
    }
};

QUICK_TEST_MAIN_WITH_SETUP(lwpe_gui_sidebar, SidebarQmlSetup)

#include "tst_sidebar_main.moc"
