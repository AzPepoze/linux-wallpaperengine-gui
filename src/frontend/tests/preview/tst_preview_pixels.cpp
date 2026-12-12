#include "preview_item.h"
#include "test_gif_fixture.h"
#include "../test_main.h"

#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>

// ============================
// Config
// ============================

namespace {

constexpr int kWaitMs = 5000;
constexpr int kSettleMs = 80;
constexpr int kWindowWidth = 512;
constexpr int kItemSize = 128;
constexpr int kSampleY = 64;
constexpr int kCenterX = 64;

const QString kHostQml = QStringLiteral(R"(
import QtQuick
import QtQuick.Window
import LwpeGui.Preview

Window {
    width: 512
    height: 256
    visible: true
    color: "white"
    property var culledItem: culled
    property var reuseItem: reuse

    PreviewItem {
        id: culled
        objectName: "culled"
        x: 0
        y: 0
        width: 128
        height: 128
        gifSource: ctxGif
        active: true
    }

    PreviewItem {
        id: reuse
        objectName: "reuse"
        x: 144
        y: 0
        width: 128
        height: 128
        gifSource: ctxSlowGif
        active: true
    }
})");

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString sampleName(const QImage &frame, QQuickItem *item, int dx, int dy) {
    const QPointF scene = item->mapToScene(QPointF(dx, dy));
    return frame.pixelColor(scene.toPoint()).name();
}

} // namespace

// ============================
// Tests
// ============================

class TstPreviewPixels : public QObject {
    Q_OBJECT

  private slots:
    void cullAndResumeKeepSameFramePixels();
    void sourceChangeWhileOffscreenNeverShowsPreviousFrame();

  private:
    QTemporaryDir m_dir;
    QQmlEngine m_engine;
    QObject *m_host = nullptr;
    QQuickWindow *m_window = nullptr;
    QQuickItem *m_culledItem = nullptr;
    QQuickItem *m_reuseItem = nullptr;
    QString m_gif;
    QString m_slowGif;
    QString m_slowOtherGif;

    bool createHost();
    QImage grab() const;
};

bool TstPreviewPixels::createHost() {
    if (m_host) {
        return true;
    }
    m_gif = m_dir.filePath(QStringLiteral("animated.gif"));
    m_slowGif = m_dir.filePath(QStringLiteral("slow.gif"));
    m_slowOtherGif = m_dir.filePath(QStringLiteral("slow-other.gif"));
    if (!preview_test::writeAnimatedGif(m_gif) || !preview_test::writeSlowGif(m_slowGif)
        || !preview_test::writeSlowOtherGif(m_slowOtherGif)) {
        return false;
    }
    m_engine.rootContext()->setContextProperty(QStringLiteral("ctxGif"), QUrl::fromLocalFile(m_gif));
    m_engine.rootContext()->setContextProperty(QStringLiteral("ctxSlowGif"), QUrl::fromLocalFile(m_slowGif));
    m_engine.rootContext()->setContextProperty(QStringLiteral("ctxSlowOther"), QUrl::fromLocalFile(m_slowOtherGif));
    QQmlComponent component(&m_engine);
    component.setData(kHostQml.toUtf8(), QUrl());
    if (!component.isReady()) {
        qWarning() << component.errorString();
        return false;
    }
    m_host = component.create();
    if (!m_host) {
        return false;
    }
    m_window = qobject_cast<QQuickWindow *>(m_host);
    m_culledItem = m_host->property("culledItem").value<QQuickItem *>();
    m_reuseItem = m_host->property("reuseItem").value<QQuickItem *>();
    return m_window && m_culledItem && m_reuseItem;
}

QImage TstPreviewPixels::grab() const {
    QCoreApplication::processEvents();
    return m_window->grabWindow();
}

void TstPreviewPixels::cullAndResumeKeepSameFramePixels() {
    QVERIFY(createHost());
    QTRY_VERIFY_WITH_TIMEOUT(m_culledItem->property("playing").toBool(), kWaitMs);
    QTRY_VERIFY_WITH_TIMEOUT(m_culledItem->property("currentFrame").toInt() == 1, kWaitMs);
    const QImage before = grab();
    const QString beforeCenter = sampleName(before, m_culledItem, kCenterX, kSampleY);

    m_culledItem->setProperty("active", false);
    QTRY_VERIFY_WITH_TIMEOUT(!m_culledItem->property("playing").toBool(), kWaitMs);
    // Decoded frames stay cached on the item, so culling neither drops them nor restarts playback.
    QVERIFY(m_culledItem->property("ready").toBool());
    QCOMPARE(m_culledItem->property("currentFrame").toInt(), 1);
    const QImage culled = grab();
    QCOMPARE(sampleName(culled, m_culledItem, kCenterX, kSampleY), beforeCenter);

    m_culledItem->setProperty("active", true);
    QTRY_VERIFY_WITH_TIMEOUT(m_culledItem->property("playing").toBool(), kWaitMs);
    const QImage resumed = grab();
    QCOMPARE(sampleName(resumed, m_culledItem, kCenterX, kSampleY), beforeCenter);
}

void TstPreviewPixels::sourceChangeWhileOffscreenNeverShowsPreviousFrame() {
    QVERIFY(createHost());
    QTRY_VERIFY_WITH_TIMEOUT(m_reuseItem->property("ready").toBool(), kWaitMs);
    QTest::qWait(kSettleMs);
    const QImage before = grab();
    const QString previousCenter = sampleName(before, m_reuseItem, kCenterX, kSampleY);
    const qreal homeX = m_reuseItem->x();

    // Pooled while offscreen, then rebound to a new source before it scrolls back in.
    m_reuseItem->setProperty("x", kWindowWidth + kItemSize);
    QTRY_VERIFY_WITH_TIMEOUT(!m_reuseItem->property("playing").toBool(), kWaitMs);
    m_reuseItem->setProperty("gifSource", QUrl::fromLocalFile(m_slowOtherGif));
    QCOMPARE(m_reuseItem->property("currentFrame").toInt(), 0);
    QVERIFY(!m_reuseItem->property("ready").toBool());
    m_reuseItem->setProperty("x", homeX);
    const QImage switched = grab();
    QVERIFY(sampleName(switched, m_reuseItem, kCenterX, kSampleY) != previousCenter);

    QTRY_VERIFY_WITH_TIMEOUT(m_reuseItem->property("ready").toBool(), kWaitMs);
    QTest::qWait(kSettleMs);
    const QImage after = grab();
    QVERIFY(sampleName(after, m_reuseItem, kCenterX, kSampleY) != previousCenter);
}

LWPE_GUI_REGISTER_TEST(TstPreviewPixels)

#include "tst_preview_pixels.moc"
