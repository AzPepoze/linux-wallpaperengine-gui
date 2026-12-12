#include "test_gif_fixture.h"

#include <QQmlContext>
#include <QQmlEngine>
#include <QTemporaryDir>
#include <QTest>
#include <QtQuickTest>

// ============================
// Config
// ============================

namespace {

constexpr char kGifPathProperty[] = "gifUrl";
constexpr char kGifFileName[] = "animated.gif";
constexpr char kOnceGifPathProperty[] = "onceGifUrl";
constexpr char kOnceGifFileName[] = "once.gif";

} // namespace

// ============================
// Entry point
// ============================

class PreviewSetup : public QObject {
    Q_OBJECT

  public slots:
    void qmlEngineAvailable(QQmlEngine *engine) {
        const QString gifPath = m_dir.filePath(QLatin1String(kGifFileName));
        preview_test::writeAnimatedGif(gifPath);
        engine->rootContext()->setContextProperty(QLatin1String(kGifPathProperty),
                                                  QUrl::fromLocalFile(gifPath).toString());
        const QString onceGifPath = m_dir.filePath(QLatin1String(kOnceGifFileName));
        preview_test::writeGif(onceGifPath, preview_test::onceGifBytes());
        engine->rootContext()->setContextProperty(QLatin1String(kOnceGifPathProperty),
                                                  QUrl::fromLocalFile(onceGifPath).toString());
    }

  private:
    QTemporaryDir m_dir;
};

QUICK_TEST_MAIN_WITH_SETUP(lwpe_gui_preview, PreviewSetup)

#include "tst_main.moc"
