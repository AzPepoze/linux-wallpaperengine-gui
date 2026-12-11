#include "preview_item.h"
#include "test_strip_fixture.h"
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
constexpr int kLeftThirdX = 34;
constexpr int kRightThirdX = 94;
constexpr int kCenterX = 64;

const QString kHostQml = QStringLiteral(R"(
import QtQuick
import QtQuick.Window
import LwpeGui.Controls
import LwpeGui.Preview

Window {
    width: 512
    height: 256
    visible: true
    color: "white"
    property var posterItem: posterDecoded
    property var culledItem: culled
    property var reuseItem: reuse

    AnimatedPreviewImage {
        id: posterDecoded
        objectName: "posterDecoded"
        x: 0
        y: 0
        width: 128
        height: 128
        source: ""
        posterSource: ctxWidePoster
        stripSource: ctxWideStrip
        stripFrameWidth: 256
        stripFrameHeight: 144
        stripFrameCount: 3
        stripFrameDurationMs: 10000
        animate: false
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 128
        sourceSize.height: 128
    }

    PreviewItem {
        id: culled
        objectName: "culled"
        x: 144
        y: 0
        width: 128
        height: 128
        stripSource: ctxWideStrip
        stripFrameWidth: 256
        stripFrameHeight: 144
        stripFrameCount: 3
        stripFrameDurationMs: 250
        active: true
    }

    PreviewItem {
        id: reuse
        objectName: "reuse"
        x: 288
        y: 0
        width: 128
        height: 128
        stripSource: ctxWideStrip
        stripFrameWidth: 256
        stripFrameHeight: 144
        stripFrameCount: 3
        stripFrameDurationMs: 10000
        active: true
    }
})");

} // namespace

// ============================
// Helpers
// ============================

namespace {

QColor pixelAt(const QImage &frame, QQuickItem *item, int dx, int dy) {
    const QPointF scene = item->mapToScene(QPointF(dx, dy));
    return frame.pixelColor(scene.toPoint());
}

QString sampleName(const QImage &frame, QQuickItem *item, int dx, int dy) {
    return pixelAt(frame, item, dx, dy).name();
}

} // namespace

// ============================
// Tests
// ============================

class TstPreviewPixels : public QObject {
    Q_OBJECT

  private slots:
    void posterAndDecodedShareGeometry();
    void cullAndResumeKeepSameFramePixels();
    void sourceChangeWhileOffscreenNeverShowsPreviousFrame();

  private:
    QTemporaryDir m_dir;
    QQmlEngine m_engine;
    QObject *m_host = nullptr;
    QQuickWindow *m_window = nullptr;
    QQuickItem *m_posterItem = nullptr;
    QQuickItem *m_culledItem = nullptr;
    QQuickItem *m_reuseItem = nullptr;
    QString m_wideStrip;
    QString m_otherStrip;
    QString m_widePoster;

    bool createHost();
    QImage grab() const;
};

bool TstPreviewPixels::createHost() {
    if (m_host) {
        return true;
    }
    m_wideStrip = m_dir.filePath(QStringLiteral("wide-strip.png"));
    m_otherStrip = m_dir.filePath(QStringLiteral("other-strip.png"));
    m_widePoster = m_dir.filePath(QStringLiteral("wide-poster.png"));
    if (!preview_test::writeBandStrip(m_wideStrip, preview_test::kBandFrameCount, preview_test::kWideFrameWidth,
                                      preview_test::kWideFrameHeight, preview_test::kBandFirstHue)
        || !preview_test::writeBandStrip(m_otherStrip, preview_test::kBandFrameCount, preview_test::kWideFrameWidth,
                                         preview_test::kWideFrameHeight, preview_test::kBandOtherHue)
        || !preview_test::writeBandImage(m_widePoster, preview_test::kWideFrameWidth, preview_test::kWideFrameHeight,
                                         preview_test::kBandFirstHue)) {
        return false;
    }
    m_engine.rootContext()->setContextProperty(QStringLiteral("ctxWideStrip"), QUrl::fromLocalFile(m_wideStrip));
    m_engine.rootContext()->setContextProperty(QStringLiteral("ctxOtherStrip"), QUrl::fromLocalFile(m_otherStrip));
    m_engine.rootContext()->setContextProperty(QStringLiteral("ctxWidePoster"), QUrl::fromLocalFile(m_widePoster));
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
    m_posterItem = m_host->property("posterItem").value<QQuickItem *>();
    m_culledItem = m_host->property("culledItem").value<QQuickItem *>();
    m_reuseItem = m_host->property("reuseItem").value<QQuickItem *>();
    return m_window && m_posterItem && m_culledItem && m_reuseItem;
}

QImage TstPreviewPixels::grab() const {
    QCoreApplication::processEvents();
    return m_window->grabWindow();
}

void TstPreviewPixels::posterAndDecodedShareGeometry() {
    QVERIFY(createHost());
    QTRY_VERIFY_WITH_TIMEOUT(m_posterItem->property("status").toInt() == 1, kWaitMs);
    QTest::qWait(kSettleMs);
    const QImage poster = grab();

    m_posterItem->setProperty("animate", true);
    QTRY_VERIFY_WITH_TIMEOUT(m_posterItem->property("stripReady").toBool(), kWaitMs);
    QTest::qWait(kSettleMs);
    const QImage decoded = grab();

    // Sample points sit where center-crop and stretch/fit disagree, so equality means identical geometry.
    QCOMPARE(sampleName(decoded, m_posterItem, kLeftThirdX, kSampleY),
             sampleName(poster, m_posterItem, kLeftThirdX, kSampleY));
    QCOMPARE(sampleName(decoded, m_posterItem, kCenterX, kSampleY),
             sampleName(poster, m_posterItem, kCenterX, kSampleY));
    QCOMPARE(sampleName(decoded, m_posterItem, kRightThirdX, kSampleY),
             sampleName(poster, m_posterItem, kRightThirdX, kSampleY));
    // Top edge is image content under crop, background under fit.
    QCOMPARE(sampleName(decoded, m_posterItem, kCenterX, 4), sampleName(poster, m_posterItem, kCenterX, 4));
    QCOMPARE(sampleName(poster, m_posterItem, kCenterX, 4), sampleName(poster, m_posterItem, kCenterX, kSampleY));
}

void TstPreviewPixels::cullAndResumeKeepSameFramePixels() {
    QVERIFY(createHost());
    QTRY_VERIFY_WITH_TIMEOUT(m_culledItem->property("playing").toBool(), kWaitMs);
    QTRY_VERIFY_WITH_TIMEOUT(m_culledItem->property("currentFrame").toInt() == 1, kWaitMs);
    const QImage before = grab();
    const QString beforeCenter = sampleName(before, m_culledItem, kCenterX, kSampleY);

    m_culledItem->setProperty("active", false);
    QTRY_VERIFY_WITH_TIMEOUT(!m_culledItem->property("playing").toBool(), kWaitMs);
    // Decoded frames stay cached on the item, so culling neither drops them nor swaps in the poster.
    QVERIFY(m_culledItem->property("ready").toBool());
    QCOMPARE(m_culledItem->property("currentFrame").toInt(), 1);
    const QImage culled = grab();
    QCOMPARE(sampleName(culled, m_culledItem, kCenterX, kSampleY), beforeCenter);

    m_culledItem->setProperty("active", true);
    QTRY_VERIFY_WITH_TIMEOUT(m_culledItem->property("playing").toBool(), kWaitMs);
    const QImage resumed = grab();
    QCOMPARE(sampleName(resumed, m_culledItem, kCenterX, kSampleY), beforeCenter);
    QCOMPARE(sampleName(resumed, m_culledItem, kLeftThirdX, kSampleY),
             sampleName(before, m_culledItem, kLeftThirdX, kSampleY));
    QCOMPARE(sampleName(resumed, m_culledItem, kRightThirdX, kSampleY),
             sampleName(before, m_culledItem, kRightThirdX, kSampleY));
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
    m_reuseItem->setProperty("stripSource", QUrl::fromLocalFile(m_otherStrip));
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
