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
constexpr char kGifPathProperty[] = "gifUrl";
constexpr char kGifFileName[] = "animated.gif";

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
        const QString gifPath = m_dir.filePath(QLatin1String(kGifFileName));
        preview_test::writeAnimatedGif(gifPath);
        engine->rootContext()->setContextProperty(QLatin1String(kGifPathProperty),
                                                  QUrl::fromLocalFile(gifPath).toString());
    }

  private:
    QTemporaryDir m_dir;
};

QUICK_TEST_MAIN_WITH_SETUP(lwpe_gui_preview, PreviewSetup)

#include "tst_main.moc"
