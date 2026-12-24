#include "preview_frame_cache.h"
#include "preview_item.h"
#include "preview_player.h"
#include "test_gif_fixture.h"
#include "../test_main.h"

#include <QTemporaryDir>
#include <QTest>

#include <memory>

// ============================
// Config
// ============================

namespace {

constexpr int kFrameSizePx = 16;
constexpr int kFrameDelayMs = 50;
constexpr int kCacheFrameCount = 4;
constexpr int kCacheSlots = 3;
constexpr int kOneDecodeThread = 1;
constexpr int kWaitMs = 5000;

} // namespace

// ============================
// Helpers
// ============================

namespace {

DecodedAnimationPtr animationOfBytes(int count, qsizetype bytesPerFrame) {
    DecodedAnimation animation;
    const int side = static_cast<int>(bytesPerFrame / 4);
    for (int i = 0; i < count; ++i) {
        animation.frames.emplace_back(side, 1, QImage::Format_ARGB32);
        animation.frameDelaysMs.push_back(kFrameDelayMs);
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
    void decodedGifIsDeliveredAndCached();
    void itemOutlivesPlayer();

  private:
    QTemporaryDir m_dir;
    void writeGif(const QString &name, QString &path, QUrl &source);
};

void TstPreviewPlayer::writeGif(const QString &name, QString &path, QUrl &source) {
    path = m_dir.filePath(name);
    QVERIFY2(preview_test::writeAnimatedGif(path), qPrintable(path));
    source = QUrl::fromLocalFile(path);
}

void TstPreviewPlayer::cacheEvictsLeastRecentlyUsedAtBudget() {
    const qsizetype frameBytes = static_cast<qsizetype>(kFrameSizePx) * kFrameSizePx * 4;
    const qsizetype clipBytes = frameBytes * kCacheFrameCount;
    PreviewFrameCache cache(clipBytes * kCacheSlots);

    for (int i = 0; i < kCacheSlots + 1; ++i) {
        cache.insert(QStringLiteral("gif-%1").arg(i), animationOfBytes(kCacheFrameCount, frameBytes));
    }
    QCOMPARE(cache.count(), kCacheSlots);
    QVERIFY(cache.bytes() <= clipBytes * kCacheSlots);
    QVERIFY(!cache.find(QStringLiteral("gif-0")));
    QVERIFY(cache.find(QStringLiteral("gif-%1").arg(kCacheSlots)));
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

    QString firstPath;
    QString secondPath;
    QString thirdPath;
    QUrl first;
    QUrl second;
    QUrl third;
    writeGif(QStringLiteral("first.gif"), firstPath, first);
    writeGif(QStringLiteral("second.gif"), secondPath, second);
    writeGif(QStringLiteral("third.gif"), thirdPath, third);
    const QSize size(kFrameSizePx, kFrameSizePx);

    player.requestGif(&keptItem, first, preview_test::animatedGifBytes(), size);
    player.requestGif(&droppedItem, second, preview_test::animatedGifBytes(), size);
    player.requestGif(&queuedItem, third, preview_test::animatedGifBytes(), size);
    QCOMPARE(player.pendingCount(), 2);

    player.cancel(&droppedItem);
    QCOMPARE(player.pendingCount(), 1);

    QTRY_VERIFY_WITH_TIMEOUT(keptItem.ready(), kWaitMs);
    QTRY_VERIFY_WITH_TIMEOUT(queuedItem.ready(), kWaitMs);
    QVERIFY(!droppedItem.ready());
}

void TstPreviewPlayer::decodedGifIsDeliveredAndCached() {
    PreviewPlayer player(kCacheFrameCount * kCacheSlots * 1024, kOneDecodeThread);
    PreviewItem first;
    PreviewItem second;
    QString path;
    QUrl source;
    writeGif(QStringLiteral("animated.gif"), path, source);
    const QSize size(preview_test::kGifFrameSize, preview_test::kGifFrameSize);

    player.requestGif(&first, source, preview_test::animatedGifBytes(), size);
    QTRY_VERIFY_WITH_TIMEOUT(first.ready(), kWaitMs);
    QCOMPARE(first.frameCount(), preview_test::kGifFrameCount);

    player.requestGif(&second, source, preview_test::animatedGifBytes(), size);
    QVERIFY(second.ready());
    QCOMPARE(second.frameCount(), preview_test::kGifFrameCount);
}

void TstPreviewPlayer::itemOutlivesPlayer() {
    auto item = std::make_unique<PreviewItem>();
    QString path;
    QUrl source;
    writeGif(QStringLiteral("outlives.gif"), path, source);
    const QSize size(preview_test::kGifFrameSize, preview_test::kGifFrameSize);

    PreviewPlayer::instance()->requestGif(item.get(), source, preview_test::animatedGifBytes(), size);
    QTRY_VERIFY_WITH_TIMEOUT(item->ready(), kWaitMs);

    delete PreviewPlayer::instance();
    item.reset();

    QVERIFY(PreviewPlayer::instance());
    auto next = std::make_unique<PreviewItem>();
    QVERIFY(next);
}

LWPE_GUI_REGISTER_TEST(TstPreviewPlayer)

#include "tst_preview_player.moc"
