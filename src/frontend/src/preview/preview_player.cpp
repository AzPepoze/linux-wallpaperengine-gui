#include "preview_player.h"

#include "preview_item.h"

#include <QCoreApplication>
#include <QRunnable>
#include <QThread>

#include <algorithm>
#include <optional>

// ============================
// Config
// ============================

namespace {

constexpr int kTickRateHz = 60;
constexpr int kTickMs = 1000 / kTickRateHz;
constexpr qint64 kMaxFrameDeltaMs = 250;
constexpr qint64 kCacheBytes = 256LL * 1024 * 1024;
constexpr int kMinDecodeThreads = 1;

} // namespace

// ============================
// Helpers
// ============================

namespace {

int defaultDecodeThreads() {
    return std::max(kMinDecodeThreads, QThread::idealThreadCount() / 2);
}

QString cacheKey(const StripLayout &layout, const QSize &targetSize) {
    // Loops and frame timing change playback, so cards sharing one strip file must not share those fields.
    return QStringLiteral("%1|%2|%3x%4|%5|%6|%7x%8")
        .arg(layout.path)
        .arg(layout.loops)
        .arg(layout.frameWidth)
        .arg(layout.frameHeight)
        .arg(layout.frameCount)
        .arg(layout.frameDurationMs)
        .arg(targetSize.width())
        .arg(targetSize.height());
}

QString cacheKey(const QUrl &source, const QSize &targetSize) {
    return QStringLiteral("gif|%1|%2x%3").arg(source.toString()).arg(targetSize.width()).arg(targetSize.height());
}

} // namespace

// ============================
// Main logic
// ============================

PreviewPlayer *PreviewPlayer::instance() {
    static PreviewPlayer *player = new PreviewPlayer(kCacheBytes, defaultDecodeThreads(), QCoreApplication::instance());
    return player;
}

PreviewPlayer::PreviewPlayer(qint64 cacheBytes, int decodeThreads, QObject *parent)
    : QObject(parent), m_cache(cacheBytes), m_decodeLimit(std::max(kMinDecodeThreads, decodeThreads)) {
    m_clock.setTimerType(Qt::PreciseTimer);
    m_clock.setInterval(kTickMs);
    connect(&m_clock, &QTimer::timeout, this, &PreviewPlayer::tick);
    m_pool.setMaxThreadCount(m_decodeLimit);
}

PreviewPlayer::~PreviewPlayer() {
    m_pool.waitForDone();
}

void PreviewPlayer::request(PreviewItem *item, const StripLayout &layout, const QSize &targetSize) {
    cancel(item);
    LoadRequest load;
    load.item = item;
    load.layout = layout;
    load.targetSize = targetSize;
    m_queue.append(load);
    pump();
}

void PreviewPlayer::requestGif(PreviewItem *item, const QUrl &source, const QByteArray &bytes,
                               const QSize &targetSize) {
    cancel(item);
    LoadRequest load;
    load.item = item;
    load.targetSize = targetSize;
    load.gifSource = source;
    load.gifBytes = bytes;
    load.isGif = true;
    m_queue.append(load);
    pump();
}

void PreviewPlayer::cancel(PreviewItem *item) {
    m_queue.removeIf([item](const LoadRequest &request) { return request.item == item; });
    for (InFlight &flight : m_inFlight) {
        flight.waiters.removeAll(item);
    }
}

// Saved per animation (source and size), so a card whose delegate was recycled
// through other wallpapers resumes where this wallpaper stopped, not at frame 0.
void PreviewPlayer::savePlayback(PreviewItem *item) {
    if (!item->m_animation || item->m_animation->frames.empty() || item->m_animationKey.isEmpty()) {
        return;
    }
    m_savedPlayback.insert(item->m_animationKey, item->m_playback);
}

// Tracked items are every card that could play; only the ones on screen get attached.
void PreviewPlayer::track(PreviewItem *item) {
    if (m_tracked.contains(item)) {
        return;
    }
    m_tracked.append(item);
    startClock();
}

void PreviewPlayer::forget(PreviewItem *item) {
    m_tracked.removeOne(item);
    detach(item);
    stopClockIfIdle();
}

void PreviewPlayer::startClock() {
    if (!m_clock.isActive()) {
        m_frameTimer.restart();
        m_clock.start();
    }
}

void PreviewPlayer::stopClockIfIdle() {
    if (m_tracked.isEmpty()) {
        m_clock.stop();
    }
}

void PreviewPlayer::attach(PreviewItem *item) {
    if (m_playing.contains(item)) {
        return;
    }
    m_playing.append(item);
    emit playingCountChanged();
}

void PreviewPlayer::detach(PreviewItem *item) {
    savePlayback(item);
    if (!m_playing.removeOne(item)) {
        return;
    }
    emit playingCountChanged();
}

int PreviewPlayer::playingCount() const {
    return static_cast<int>(m_playing.size());
}

int PreviewPlayer::pendingCount() const {
    return static_cast<int>(m_queue.size());
}

void PreviewPlayer::tick() {
    const qint64 deltaMs = std::min(m_frameTimer.restart(), kMaxFrameDeltaMs);
    const QList<PreviewItem *> wasPlaying = m_playing;
    for (PreviewItem *item : QList<PreviewItem *>(m_tracked)) {
        item->syncViewport();
    }
    // Items attached by this tick were not playing during deltaMs, so it must not advance them.
    for (PreviewItem *item : wasPlaying) {
        if (m_playing.contains(item)) {
            item->advancePlayback(deltaMs);
        }
    }
}

// Newest request first: the card that just came into view loads before older ones.
void PreviewPlayer::pump() {
    while (!m_queue.isEmpty()) {
        const LoadRequest request = m_queue.takeLast();
        const QString key = request.isGif ? cacheKey(request.gifSource, request.targetSize)
                                          : cacheKey(request.layout, request.targetSize);
        if (DecodedAnimationPtr animation = m_cache.find(key)) {
            deliver(request.item, key, animation);
            continue;
        }
        if (auto flight = m_inFlight.find(key); flight != m_inFlight.end()) {
            flight->waiters.append(request.item);
            continue;
        }
        if (m_activeDecodes >= m_decodeLimit) {
            m_queue.append(request);
            return;
        }
        startDecode(key, request);
    }
}

void PreviewPlayer::startDecode(const QString &key, const LoadRequest &request) {
    m_inFlight.insert(key, InFlight{{request.item}});
    ++m_activeDecodes;
    m_pool.start(QRunnable::create([this, key, isGif = request.isGif, layout = request.layout, bytes = request.gifBytes,
                                    size = request.targetSize] {
        const DecodedAnimation decoded = isGif ? decodeGifAnimation(bytes, size) : decodeStripAnimation(layout, size);
        auto animation = std::make_shared<const DecodedAnimation>(decoded);
        QMetaObject::invokeMethod(this, [this, key, animation] { finishDecode(key, animation); }, Qt::QueuedConnection);
    }));
}

void PreviewPlayer::finishDecode(const QString &key, const DecodedAnimationPtr &animation) {
    --m_activeDecodes;
    m_cache.insert(key, animation);
    const QList<PreviewItem *> waiters = m_inFlight.take(key).waiters;
    for (PreviewItem *item : waiters) {
        deliver(item, key, animation);
    }
    pump();
}

void PreviewPlayer::deliver(PreviewItem *item, const QString &key, const DecodedAnimationPtr &animation) {
    std::optional<PlaybackState> restored;
    if (item->m_animation != animation) {
        if (auto saved = m_savedPlayback.find(key); saved != m_savedPlayback.end()) {
            restored = saved.value();
        }
    }
    item->deliverAnimation(animation, key, restored);
}
