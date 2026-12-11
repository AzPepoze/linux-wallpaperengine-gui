#include "preview_frame_cache.h"
#include "preview_item.h"
#include "preview_player.h"
#include "test_strip_fixture.h"
#include "../test_main.h"

#include <QTemporaryDir>
#include <QTest>

// ============================
// Config
// ============================

namespace {

constexpr int kFrameSizePx = 16;
constexpr int kFramesPerStrip = 3;
constexpr int kStripFrameMs = 50;
constexpr int kCacheFrameCount = 4;
constexpr int kCacheSlots = 3;
constexpr int kOneDecodeThread = 1;
constexpr int kWaitMs = 5000;

} // namespace

// ============================
// Helpers
// ============================

namespace {

StripLayout stripLayout(const QString &path) {
    StripLayout layout;
    layout.path = path;
    layout.frameWidth = kFrameSizePx;
    layout.frameHeight = kFrameSizePx;
    layout.frameCount = kFramesPerStrip;
    layout.frameDurationMs = kStripFrameMs;
    return layout;
}

DecodedAnimationPtr animationOfBytes(int count, qsizetype bytesPerFrame) {
    DecodedAnimation animation;
    const int side = static_cast<int>(bytesPerFrame / 4);
    for (int i = 0; i < count; ++i) {
        animation.frames.emplace_back(side, 1, QImage::Format_ARGB32);
        animation.frameDelaysMs.push_back(kStripFrameMs);
    }
    return std::make_shared<const DecodedAnimation>(animation);
}

} // namespace

// ============================
// Tests
// ============================

class TstPreviewPlayer : public QObject {
    Q_OBJECT

  private slots:
    void cacheEvictsLeastRecentlyUsedAtBudget();
    void cacheFindRefreshesRecency();
    void cancelDropsQueuedWork();
    void decodedStripIsDeliveredAndCached();
    void cacheHitDeliversWithoutDecoding();
    void decodedGifIsDeliveredAndCached();

  private:
    QTemporaryDir m_dir;
    void writeStrip(const QString &name, QString &path);
};

void TstPreviewPlayer::writeStrip(const QString &name, QString &path) {
    path = m_dir.filePath(name);
    QVERIFY2(preview_test::writeStrip(path, kFramesPerStrip, kFrameSizePx), qPrintable(path));
}

void TstPreviewPlayer::cacheEvictsLeastRecentlyUsedAtBudget() {
    const qsizetype frameBytes = static_cast<qsizetype>(kFrameSizePx) * kFrameSizePx * 4;
    const qsizetype clipBytes = frameBytes * kCacheFrameCount;
    PreviewFrameCache cache(clipBytes * kCacheSlots);

    for (int i = 0; i < kCacheSlots + 1; ++i) {
        cache.insert(QStringLiteral("strip-%1").arg(i), animationOfBytes(kCacheFrameCount, frameBytes));
    }
    QCOMPARE(cache.count(), kCacheSlots);
    QVERIFY(cache.bytes() <= clipBytes * kCacheSlots);
    QVERIFY(!cache.find(QStringLiteral("strip-0")));
    QVERIFY(cache.find(QStringLiteral("strip-%1").arg(kCacheSlots)));
}

void TstPreviewPlayer::cacheFindRefreshesRecency() {
    const qsizetype frameBytes = static_cast<qsizetype>(kFrameSizePx) * kFrameSizePx * 4;
    const qsizetype clipBytes = frameBytes * kCacheFrameCount;
    PreviewFrameCache cache(clipBytes * kCacheSlots);

    cache.insert(QStringLiteral("old"), animationOfBytes(kCacheFrameCount, frameBytes));
    cache.insert(QStringLiteral("mid"), animationOfBytes(kCacheFrameCount, frameBytes));
    cache.insert(QStringLiteral("new"), animationOfBytes(kCacheFrameCount, frameBytes));
    QVERIFY(cache.find(QStringLiteral("old")));
    cache.insert(QStringLiteral("extra"), animationOfBytes(kCacheFrameCount, frameBytes));

    QVERIFY(cache.find(QStringLiteral("old")));
    QVERIFY(!cache.find(QStringLiteral("mid")));
}

void TstPreviewPlayer::cancelDropsQueuedWork() {
    PreviewPlayer player(kCacheFrameCount * kCacheSlots * 1024, kOneDecodeThread);
    PreviewItem keptItem;
    PreviewItem droppedItem;
    PreviewItem queuedItem;

    QString first;
    QString second;
    QString third;
    writeStrip(QStringLiteral("first.png"), first);
    writeStrip(QStringLiteral("second.png"), second);
    writeStrip(QStringLiteral("third.png"), third);
    const QSize size(kFrameSizePx, kFrameSizePx);

    player.request(&keptItem, stripLayout(first), size);
    player.request(&droppedItem, stripLayout(second), size);
    player.request(&queuedItem, stripLayout(third), size);
    QCOMPARE(player.pendingCount(), 2);

    player.cancel(&droppedItem);
    QCOMPARE(player.pendingCount(), 1);

    QTRY_VERIFY_WITH_TIMEOUT(keptItem.ready(), kWaitMs);
    QTRY_VERIFY_WITH_TIMEOUT(queuedItem.ready(), kWaitMs);
    QVERIFY(!droppedItem.ready());
}

void TstPreviewPlayer::decodedStripIsDeliveredAndCached() {
    PreviewPlayer player(kCacheFrameCount * kCacheSlots * 1024, kOneDecodeThread);
    PreviewItem item;
    QString path;
    writeStrip(QStringLiteral("cached.png"), path);
    const QSize size(kFrameSizePx, kFrameSizePx);

    player.request(&item, stripLayout(path), size);
    QTRY_VERIFY_WITH_TIMEOUT(item.ready(), kWaitMs);
}

void TstPreviewPlayer::cacheHitDeliversWithoutDecoding() {
    PreviewPlayer player(kCacheFrameCount * kCacheSlots * 1024, kOneDecodeThread);
    PreviewItem first;
    PreviewItem second;
    QString path;
    writeStrip(QStringLiteral("shared.png"), path);
    const QSize size(kFrameSizePx, kFrameSizePx);

    player.request(&first, stripLayout(path), size);
    QTRY_VERIFY_WITH_TIMEOUT(first.ready(), kWaitMs);

    player.request(&second, stripLayout(path), size);
    QVERIFY(second.ready());
}

void TstPreviewPlayer::decodedGifIsDeliveredAndCached() {
    PreviewPlayer player(kCacheFrameCount * kCacheSlots * 1024, kOneDecodeThread);
    PreviewItem first;
    PreviewItem second;
    const QString path = m_dir.filePath(QStringLiteral("animated.gif"));
    QVERIFY(preview_test::writeAnimatedGif(path));
    const QSize size(preview_test::kGifFrameSize, preview_test::kGifFrameSize);
    const QUrl source = QUrl::fromLocalFile(path);

    player.requestGif(&first, source, preview_test::animatedGifBytes(), size);
    QTRY_VERIFY_WITH_TIMEOUT(first.ready(), kWaitMs);
    QCOMPARE(first.frameCount(), preview_test::kGifFrameCount);

    player.requestGif(&second, source, preview_test::animatedGifBytes(), size);
    QVERIFY(second.ready());
    QCOMPARE(second.frameCount(), preview_test::kGifFrameCount);
}

LWPE_GUI_REGISTER_TEST(TstPreviewPlayer)

#include "tst_preview_player.moc"
