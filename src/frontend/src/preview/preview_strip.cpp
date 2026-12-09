#include "preview_strip.h"

#include <QImageReader>

#include <algorithm>

// ============================
// Config
// ============================

namespace {

constexpr int kInfiniteLoops = 0;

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

int gridColumns(const QImage &strip, const StripLayout &layout) {
    return strip.width() / layout.frameWidth;
}

bool gridFits(const QImage &strip, const StripLayout &layout, int columns) {
    if (columns <= 0) {
        return false;
    }
    const int rows = (layout.frameCount + columns - 1) / columns;
    return strip.height() >= rows * layout.frameHeight;
}

QImage cutFrame(const QImage &strip, const StripLayout &layout, int columns, int index, const QSize &targetSize) {
    const QRect cell((index % columns) * layout.frameWidth, (index / columns) * layout.frameHeight, layout.frameWidth,
                     layout.frameHeight);
    return strip.copy(cell).scaled(targetSize, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation);
}

} // namespace

// ============================
// Main logic
// ============================

bool StripLayout::isValid() const {
    return !path.isEmpty() && frameWidth > 0 && frameHeight > 0 && frameCount > 0 && frameDurationMs > 0;
}

PreviewFrames decodeStripFrames(const StripLayout &layout, const QSize &targetSize) {
    if (!layout.isValid() || !targetSize.isValid()) {
        return {};
    }
    const QImage strip = QImageReader(layout.path).read();
    if (strip.isNull()) {
        return {};
    }
    const int columns = gridColumns(strip, layout);
    if (!gridFits(strip, layout, columns)) {
        return {};
    }
    PreviewFrames frames;
    frames.reserve(layout.frameCount);
    for (int index = 0; index < layout.frameCount; ++index) {
        frames.push_back(cutFrame(strip, layout, columns, index, targetSize));
    }
    return frames;
}

qsizetype framesBytes(const PreviewFrames &frames) {
    qsizetype total = 0;
    for (const QImage &frame : frames) {
        total += frame.sizeInBytes();
    }
    return total;
}

bool stepPlayback(PlaybackState &state, qint64 deltaMs, const StripLayout &layout) {
    if (state.finished || !layout.isValid()) {
        return false;
    }
    const qint64 frameMs = layout.frameDurationMs;
    const qint64 cycleMs = frameMs * layout.frameCount;
    state.elapsedMs += deltaMs;

    int nextFrame = 0;
    if (layout.loops != kInfiniteLoops && state.elapsedMs >= cycleMs * playCount(layout.loops)) {
        state.elapsedMs = cycleMs * playCount(layout.loops);
        state.finished = true;
        nextFrame = layout.frameCount - 1;
    } else {
        nextFrame = static_cast<int>((state.elapsedMs / frameMs) % layout.frameCount);
    }
    const bool changed = nextFrame != state.frame;
    state.frame = nextFrame;
    return changed;
}
