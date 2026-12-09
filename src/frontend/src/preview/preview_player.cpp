#include "preview_player.h"

#include "preview_item.h"

#include <QCoreApplication>
#include <QRunnable>
#include <QThread>

#include <algorithm>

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
    return QStringLiteral("%1|%2x%3").arg(layout.path).arg(targetSize.width()).arg(targetSize.height());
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
    m_queue.append(LoadRequest{item, layout, targetSize});
    pump();
}

void PreviewPlayer::cancel(PreviewItem *item) {
    m_queue.removeIf([item](const LoadRequest &request) { return request.item == item; });
    for (InFlight &flight : m_inFlight) {
        flight.waiters.removeAll(item);
    }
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
    for (PreviewItem *item : QList<PreviewItem *>(m_tracked)) {
        item->syncViewport();
    }
    for (PreviewItem *item : QList<PreviewItem *>(m_playing)) {
        item->advancePlayback(deltaMs);
    }
}

// Newest request first: the card that just came into view loads before older ones.
void PreviewPlayer::pump() {
    while (!m_queue.isEmpty()) {
        const LoadRequest request = m_queue.takeLast();
        const QString key = cacheKey(request.layout, request.targetSize);
        if (PreviewFramesPtr frames = m_cache.find(key)) {
            request.item->deliverFrames(frames);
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
    m_pool.start(QRunnable::create([this, key, layout = request.layout, size = request.targetSize] {
        auto frames = std::make_shared<PreviewFrames>(decodeStripFrames(layout, size));
        QMetaObject::invokeMethod(this, [this, key, frames] { finishDecode(key, frames); }, Qt::QueuedConnection);
    }));
}

void PreviewPlayer::finishDecode(const QString &key, const PreviewFramesPtr &frames) {
    --m_activeDecodes;
    m_cache.insert(key, frames);
    const QList<PreviewItem *> waiters = m_inFlight.take(key).waiters;
    for (PreviewItem *item : waiters) {
        item->deliverFrames(frames);
    }
    pump();
}
