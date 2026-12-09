#pragma once

#include <QImage>
#include <QSize>
#include <QString>

#include <memory>
#include <vector>

// ============================
// Types
// ============================

struct StripLayout {
    QString path;
    int frameWidth = 0;
    int frameHeight = 0;
    int frameCount = 0;
    int frameDurationMs = 0;
    int loops = 0;

    bool isValid() const;
    bool operator==(const StripLayout &other) const = default;
};

using PreviewFrames = std::vector<QImage>;
using PreviewFramesPtr = std::shared_ptr<const PreviewFrames>;

struct PlaybackState {
    qint64 elapsedMs = 0;
    int frame = 0;
    bool finished = false;
};

// ============================
// Helpers
// ============================

// Cuts every frame out of the strip grid and scales it to cover targetSize.
// Returns an empty vector when the layout does not fit the image.
PreviewFrames decodeStripFrames(const StripLayout &layout, const QSize &targetSize);

qsizetype framesBytes(const PreviewFrames &frames);

// Advances the playhead by deltaMs. Returns true when the visible frame changed.
bool stepPlayback(PlaybackState &state, qint64 deltaMs, const StripLayout &layout);
