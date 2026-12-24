#pragma once

#include <QByteArray>
#include <QImage>
#include <QSize>
#include <QVector>

#include <memory>
#include <vector>

// ============================
// Types
// ============================

using PreviewFrames = std::vector<QImage>;
using PreviewFramesPtr = std::shared_ptr<const PreviewFrames>;

// One decoded animation: the frames, how long each stays up, and the loop count.
// Loops: 0 is infinite, -1 plays once, n>0 plays n+1 times.
struct DecodedAnimation {
    PreviewFrames frames;
    QVector<int> frameDelaysMs;
    int loops = 0;

    bool isValid() const;
    qint64 cycleMs() const;
};

using DecodedAnimationPtr = std::shared_ptr<const DecodedAnimation>;

struct PlaybackState {
    qint64 elapsedMs = 0;
    int frame = 0;
    bool finished = false;
};

// ============================
// Helpers
// ============================

// Decodes every frame of an animated image from bytes, scaled to cover targetSize.
DecodedAnimation decodeGifAnimation(const QByteArray &bytes, const QSize &targetSize);

qsizetype framesBytes(const PreviewFrames &frames);
qsizetype framesBytes(const DecodedAnimation &animation);

// Advances the playhead by deltaMs. Returns true when the visible frame changed.
bool stepPlayback(PlaybackState &state, qint64 deltaMs, const DecodedAnimation &animation);
