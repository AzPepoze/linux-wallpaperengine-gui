#include "test_strip_fixture.h"

#include <QQmlContext>
#include <QQmlEngine>
#include <QTemporaryDir>
#include <QTest>
#include <QtQuickTest>

// ============================
// Config
// ============================

namespace {

constexpr char kStripPathProperty[] = "stripUrl";
constexpr char kStripFileName[] = "long-strip.png";

} // namespace

// ============================
// Entry point
// ============================

class PreviewSetup : public QObject {
    Q_OBJECT

  public slots:
    void qmlEngineAvailable(QQmlEngine *engine) {
        const QString path = m_dir.filePath(QLatin1String(kStripFileName));
        preview_test::writeStrip(path, preview_test::kLongStripFrames, preview_test::kFrameSize);
        engine->rootContext()->setContextProperty(QLatin1String(kStripPathProperty),
                                                  QUrl::fromLocalFile(path).toString());
    }

  private:
    QTemporaryDir m_dir;
};

QUICK_TEST_MAIN_WITH_SETUP(wpe_preview, PreviewSetup)

#include "tst_main.moc"
