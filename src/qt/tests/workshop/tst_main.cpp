#include "workshop_model.h"

#include <QQmlEngine>
#include <QtQml/qqml.h>
#include <QtQuickTest>

// ============================
// Config
// ============================

namespace {

constexpr char kModuleUri[] = "Wpe.Models";
constexpr int kModuleMajor = 1;
constexpr int kModuleMinor = 0;
constexpr char kTypeName[] = "WorkshopModel";

} // namespace

// ============================
// Entry point
// ============================

class WorkshopSetup : public QObject {
    Q_OBJECT

  public slots:
    void qmlEngineAvailable(QQmlEngine *) {
        qmlRegisterType<WorkshopModel>(kModuleUri, kModuleMajor, kModuleMinor, kTypeName);
    }
};

QUICK_TEST_MAIN_WITH_SETUP(wpe_workshop, WorkshopSetup)

#include "tst_main.moc"
