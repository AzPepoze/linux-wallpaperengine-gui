#include "preview_animation.h"
#include "test_gif_fixture.h"
#include "../test_main.h"

#include <QTest>

// ============================
// Tests
// ============================

class TstPreviewAnimation : public QObject {
    Q_OBJECT

  private slots:
    void decodesGifFramesWithDelays();
    void gifPlaybackAdvancesByPerFrameDelays();
    void gifLoopCountsMapFromReader();
};

void TstPreviewAnimation::decodesGifFramesWithDelays() {
    const QSize size(preview_test::kGifFrameSize, preview_test::kGifFrameSize);
    const DecodedAnimation animation = decodeGifAnimation(preview_test::animatedGifBytes(), size);

    QVERIFY(animation.isValid());
    QCOMPARE(static_cast<int>(animation.frames.size()), preview_test::kGifFrameCount);
    QCOMPARE(animation.loops, 0);
    QVERIFY(animation.frameDelaysMs == QVector<int>({100, 300, 500}));
    QCOMPARE(animation.cycleMs(), qint64(900));

    const QPoint center(preview_test::kGifFrameSize / 2, preview_test::kGifFrameSize / 2);
    QVERIFY(animation.frames[0].pixelColor(center).red() > 200);
    QVERIFY(animation.frames[1].pixelColor(center).green() > 200);
    QVERIFY(animation.frames[2].pixelColor(center).blue() > 200);
}

void TstPreviewAnimation::gifPlaybackAdvancesByPerFrameDelays() {
    const QSize size(preview_test::kGifFrameSize, preview_test::kGifFrameSize);
    const DecodedAnimation animation = decodeGifAnimation(preview_test::animatedGifBytes(), size);
    QVERIFY(animation.isValid());

    PlaybackState state;
    QVERIFY(!stepPlayback(state, 99, animation));
    QCOMPARE(state.frame, 0);
    QVERIFY(stepPlayback(state, 1, animation));
    QCOMPARE(state.frame, 1);
    QVERIFY(!stepPlayback(state, 299, animation));
    QCOMPARE(state.frame, 1);
    QVERIFY(stepPlayback(state, 1, animation));
    QCOMPARE(state.frame, 2);
    QVERIFY(stepPlayback(state, 500, animation));
    QCOMPARE(state.frame, 0);
    QVERIFY(!state.finished);
}

void TstPreviewAnimation::gifLoopCountsMapFromReader() {
    const QSize size(preview_test::kGifFrameSize, preview_test::kGifFrameSize);

    const DecodedAnimation once = decodeGifAnimation(preview_test::onceGifBytes(), size);
    QVERIFY(once.isValid());
    QCOMPARE(once.loops, 1);
    PlaybackState onceState;
    stepPlayback(onceState, once.cycleMs() * 2 - 1, once);
    QVERIFY(!onceState.finished);
    stepPlayback(onceState, 1, once);
    QVERIFY(onceState.finished);
    QCOMPARE(onceState.frame, preview_test::kGifFrameCount - 1);

    const DecodedAnimation noLoop = decodeGifAnimation(preview_test::noLoopGifBytes(), size);
    QVERIFY(noLoop.isValid());
    QCOMPARE(noLoop.loops, -1);
    QCOMPARE(static_cast<int>(noLoop.frames.size()), 2);
    PlaybackState noLoopState;
    stepPlayback(noLoopState, noLoop.cycleMs() - 1, noLoop);
    QVERIFY(!noLoopState.finished);
    stepPlayback(noLoopState, 1, noLoop);
    QVERIFY(noLoopState.finished);
    QCOMPARE(noLoopState.frame, 1);
}

LWPE_GUI_REGISTER_TEST(TstPreviewAnimation)

#include "tst_preview_animation.moc"
