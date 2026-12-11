#include "log_model.h"

#include <QQmlContext>
#include <QQmlEngine>
#include <QtQuickTest>

// ============================
// Config
// ============================

namespace {

const QString kSampleBackend = QStringLiteral("[Backend] WARNING: sample warning");
const QString kSampleFrontend = QStringLiteral("ERROR: sample failure");
const QString kSampleWallpaper = QStringLiteral("[Wallpaper] applied");

} // namespace

// ============================
// State
// ============================

class LogsSetup : public QObject {
    Q_OBJECT

  public slots:
    void qmlEngineAvailable(QQmlEngine *engine) {
        m_store = new LogModel(nullptr, this);
        m_filter = new LogFilterModel(m_store, this);
        m_store->appendText(LogSource::Backend, kSampleBackend);
        m_store->appendText(LogSource::Frontend, kSampleFrontend);
        m_store->appendText(LogSource::Wallpaper, kSampleWallpaper);
        engine->rootContext()->setContextProperty(QStringLiteral("testLogs"), m_filter);
    }

  private:
    LogModel *m_store = nullptr;
    LogFilterModel *m_filter = nullptr;
};

// ============================
// Entry point
// ============================

QUICK_TEST_MAIN_WITH_SETUP(lwpe_gui_logs, LogsSetup)

#include "tst_main.moc"
