#include "preview_animation.h"

#include <QBuffer>
#include <QImageReader>

#include <algorithm>

// ============================
// Config
// ============================

namespace {

constexpr int kInfiniteLoops = 0;
constexpr int kFallbackFrameDelayMs = 100;
constexpr int kMaxGifFrames = 1024;

} // namespace

// ============================
// Helpers
// ============================

namespace {

int playCount(int loops) {
    if (loops < 0) {
        return 1;
    }
    return loops + 1;
}

QImage scaledFrame(const QImage &frame, const QSize &targetSize) {
    if (frame.size() == targetSize) {
        return frame;
    }
    return frame.scaled(targetSize, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation);
}

// Qt reports -1 for loop-forever and 0 when the file has no loop count; both differ from the loops meaning above.
int gifLoops(int readerLoops) {
    if (readerLoops < 0) {
        return kInfiniteLoops;
    }
    if (readerLoops == 0) {
        return -1;
    }
    return readerLoops;
}

} // namespace

// ============================
// Main logic
// ============================

bool DecodedAnimation::isValid() const {
    return !frames.empty() && static_cast<int>(frameDelaysMs.size()) == static_cast<int>(frames.size());
}

qint64 DecodedAnimation::cycleMs() const {
    qint64 total = 0;
    for (int delay : frameDelaysMs) {
        total += std::max(0, delay);
    }
    return total;
}

DecodedAnimation decodeGifAnimation(const QByteArray &bytes, const QSize &targetSize) {
    if (bytes.isEmpty() || !targetSize.isValid()) {
        return {};
    }
    QByteArray data = bytes;
    QBuffer buffer(&data);
    if (!buffer.open(QIODevice::ReadOnly)) {
        return {};
    }
    QImageReader reader(&buffer);
    // Bytes carry no file name for the plugin to sniff, so the format must come from the content.
    reader.setDecideFormatFromContent(true);
    if (!reader.canRead()) {
        return {};
    }
    DecodedAnimation animation;
    animation.loops = gifLoops(reader.loopCount());
    const int count = reader.imageCount();
    for (int index = 0;; ++index) {
        if (count > 0) {
            if (index >= count) {
                break;
            }
            // The GIF plugin reports a failed jump here while read() still lands on the frame, so ignore it.
            reader.jumpToImage(index);
        }
        const QImage frame = reader.read();
        if (frame.isNull()) {
            break;
        }
        const int delay = reader.nextImageDelay();
        animation.frames.push_back(scaledFrame(frame, targetSize));
        animation.frameDelaysMs.push_back(delay > 0 ? delay : kFallbackFrameDelayMs);
        if (static_cast<int>(animation.frames.size()) >= kMaxGifFrames) {
            break;
        }
    }
    if (animation.frames.empty()) {
        return {};
    }
    return animation;
}

qsizetype framesBytes(const PreviewFrames &frames) {
    qsizetype total = 0;
    for (const QImage &frame : frames) {
        total += frame.sizeInBytes();
    }
    return total;
}

qsizetype framesBytes(const DecodedAnimation &animation) {
    return framesBytes(animation.frames);
}

bool stepPlayback(PlaybackState &state, qint64 deltaMs, const DecodedAnimation &animation) {
    if (state.finished || !animation.isValid()) {
        return false;
    }
    const qint64 cycle = animation.cycleMs();
    if (cycle <= 0) {
        return false;
    }
    state.elapsedMs += deltaMs;

    int nextFrame = static_cast<int>(animation.frames.size()) - 1;
    if (animation.loops != kInfiniteLoops && state.elapsedMs >= cycle * playCount(animation.loops)) {
        state.elapsedMs = cycle * playCount(animation.loops);
        state.finished = true;
    } else {
        const qint64 position = state.elapsedMs % cycle;
        qint64 cumulative = 0;
        for (int index = 0; index < static_cast<int>(animation.frameDelaysMs.size()); ++index) {
            cumulative += animation.frameDelaysMs[index];
            if (position < cumulative) {
                nextFrame = index;
                break;
            }
        }
    }
    const bool changed = nextFrame != state.frame;
    state.frame = nextFrame;
    return changed;
}
