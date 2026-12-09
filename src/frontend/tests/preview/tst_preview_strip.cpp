#include "preview_strip.h"
#include "test_strip_fixture.h"
#include "../test_main.h"

#include <QTemporaryDir>
#include <QTest>

// ============================
// Config
// ============================

namespace {

constexpr int kTestFrameMs = 100;
constexpr int kTestFrameCount = 4;
constexpr int kHalfFrameMs = kTestFrameMs / 2;
constexpr int kSmallFrameSize = 8;

} // namespace

// ============================
// Helpers
// ============================

namespace {

StripLayout layoutWith(int frameCount, int loops) {
    StripLayout layout;
    layout.path = QStringLiteral("unused.png");
    layout.frameWidth = kSmallFrameSize;
    layout.frameHeight = kSmallFrameSize;
    layout.frameCount = frameCount;
    layout.frameDurationMs = kTestFrameMs;
    layout.loops = loops;
    return layout;
}

} // namespace

// ============================
// Tests
// ============================

class TstPreviewStrip : public QObject {
    Q_OBJECT

  private slots:
    void playbackAdvancesByElapsedTime();
    void playOnceStopsOnLastFrame();
    void countedLoopsPlayNPlusOneTimes();
    void decodesStripWiderThanTextureLimit();
    void rejectsLayoutThatDoesNotFitImage();
};

void TstPreviewStrip::playbackAdvancesByElapsedTime() {
    const StripLayout layout = layoutWith(kTestFrameCount, 0);
    PlaybackState state;

    QVERIFY(!stepPlayback(state, kHalfFrameMs, layout));
    QCOMPARE(state.frame, 0);
    QVERIFY(stepPlayback(state, kHalfFrameMs, layout));
    QCOMPARE(state.frame, 1);
    QVERIFY(stepPlayback(state, 3 * kTestFrameMs, layout));
    QCOMPARE(state.frame, 0);
    QVERIFY(!state.finished);
}

void TstPreviewStrip::playOnceStopsOnLastFrame() {
    const StripLayout layout = layoutWith(kTestFrameCount, -1);
    PlaybackState state;

    stepPlayback(state, kTestFrameCount * kTestFrameMs - 1, layout);
    QCOMPARE(state.frame, kTestFrameCount - 1);
    QVERIFY(!state.finished);

    stepPlayback(state, 1, layout);
    QVERIFY(state.finished);
    QCOMPARE(state.frame, kTestFrameCount - 1);
    QVERIFY(!stepPlayback(state, kTestFrameMs, layout));
}

void TstPreviewStrip::countedLoopsPlayNPlusOneTimes() {
    constexpr int kLoops = 2;
    const StripLayout layout = layoutWith(kTestFrameCount, kLoops);
    PlaybackState state;

    stepPlayback(state, kTestFrameCount * kTestFrameMs * (kLoops + 1) - 1, layout);
    QVERIFY(!state.finished);
    stepPlayback(state, 1, layout);
    QVERIFY(state.finished);
}

void TstPreviewStrip::decodesStripWiderThanTextureLimit() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString path = dir.filePath(QStringLiteral("wide-strip.png"));
    QVERIFY(preview_test::writeStrip(path, preview_test::kLongStripFrames, preview_test::kFrameSize));

    StripLayout layout;
    layout.path = path;
    layout.frameWidth = preview_test::kFrameSize;
    layout.frameHeight = preview_test::kFrameSize;
    layout.frameCount = preview_test::kLongStripFrames;
    layout.frameDurationMs = preview_test::kLongStripFrameMs;

    const PreviewFrames frames = decodeStripFrames(layout, QSize(preview_test::kFrameSize, preview_test::kFrameSize));
    QCOMPARE(static_cast<int>(frames.size()), preview_test::kLongStripFrames);

    const int lastIndex = preview_test::kLongStripFrames - 1;
    const QPoint center(preview_test::kFrameSize / 2, preview_test::kFrameSize / 2);
    QCOMPARE(frames[lastIndex].pixelColor(center).rgba(), preview_test::frameColor(lastIndex).rgba());
}

void TstPreviewStrip::rejectsLayoutThatDoesNotFitImage() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString path = dir.filePath(QStringLiteral("short-strip.png"));
    QVERIFY(preview_test::writeStrip(path, kTestFrameCount, kSmallFrameSize));

    StripLayout layout = layoutWith(kTestFrameCount * 3, 0);
    layout.path = path;
    layout.frameWidth = kSmallFrameSize;
    layout.frameHeight = kSmallFrameSize;
    QVERIFY(decodeStripFrames(layout, QSize(kSmallFrameSize, kSmallFrameSize)).empty());
}

WPE_REGISTER_TEST(TstPreviewStrip)

#include "tst_preview_strip.moc"
