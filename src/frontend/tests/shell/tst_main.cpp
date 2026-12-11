#include "i18n.h"

#include <QCoreApplication>
#include <QQmlEngine>
#include <QSettings>
#include <QTemporaryDir>
#include <QtQuickTest>

// ============================
// State
// ============================

namespace {

QTemporaryDir &settingsDir() {
    static QTemporaryDir dir;
    return dir;
}

I18n &i18n() {
    static I18n instance;
    return instance;
}

} // namespace

// ============================
// Entry point
// ============================

class ShellSetup : public QObject {
    Q_OBJECT

  public:
    ShellSetup() = default;

  public slots:
    void applicationAvailable() {
        QSettings::setDefaultFormat(QSettings::IniFormat);
        QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, settingsDir().path());
        QCoreApplication::setOrganizationName(QStringLiteral("lwpe-gui-shell-tests"));
        QCoreApplication::setApplicationName(QStringLiteral("lwpe-gui-shell-tests"));
        qmlRegisterSingletonInstance("LwpeGui.App", 1, 0, "I18n", &i18n());
    }
};

QUICK_TEST_MAIN_WITH_SETUP(lwpe_gui_shell, ShellSetup)

#include "tst_main.moc"
