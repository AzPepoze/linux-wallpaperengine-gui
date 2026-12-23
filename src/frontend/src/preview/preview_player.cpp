#include "preview_player.h"

#include "preview_item.h"

#include <QCoreApplication>
#include <QFile>
#include <QPointer>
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

QString cacheKey(const QUrl &source, const QSize &targetSize) {
    return QStringLiteral("gif|%1|%2x%3").arg(source.toString()).arg(targetSize.width()).arg(targetSize.height());
}

QByteArray readFileBytes(const QString &path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return file.readAll();
}

} // namespace

// ============================
// Main logic
// ============================

PreviewPlayer *PreviewPlayer::instance() {
    static QPointer<PreviewPlayer> player;
    if (!player) {
        player = new PreviewPlayer(kCacheBytes, defaultDecodeThreads(), QCoreApplication::instance());
    }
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

void PreviewPlayer::requestGif(PreviewItem *item, const QUrl &source, const QByteArray &bytes,
                               const QSize &targetSize) {
    LoadRequest load;
    load.item = item;
    load.targetSize = targetSize;
    load.gifSource = source;
    load.gifBytes = bytes;
    enqueue(load);
}

// The pool task reads the file, so the GUI thread never touches the disk.
void PreviewPlayer::requestLocalGif(PreviewItem *item, const QUrl &source, const QString &path,
                                    const QSize &targetSize) {
    LoadRequest load;
    load.item = item;
    load.targetSize = targetSize;
    load.gifSource = source;
    load.gifPath = path;
    enqueue(load);
}

void PreviewPlayer::enqueue(const LoadRequest &load) {
    cancel(load.item);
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
        const QString key = cacheKey(request.gifSource, request.targetSize);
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
    m_pool.start(QRunnable::create([this, key, bytes = request.gifBytes, path = request.gifPath,
                                    size = request.targetSize] {
        const QByteArray data = path.isEmpty() ? bytes : readFileBytes(path);
        const DecodedAnimation decoded = decodeGifAnimation(data, size);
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
