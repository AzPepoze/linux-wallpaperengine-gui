#pragma once

#include <QColor>
#include <QImage>
#include <QString>

// ============================
// Helpers
// ============================

namespace preview_test {

constexpr int kFrameSize = 256;
constexpr int kLongStripFrames = 40;
constexpr int kLongStripFrameMs = 20;

inline int stripColumns(int frameCount) {
    int columns = 1;
    while (columns * columns < frameCount) {
        ++columns;
    }
    return columns;
}

inline QColor frameColor(int index) {
    return QColor::fromHsv((index * 37) % 360, 255, 255);
}

// Writes a PNG grid of frameCount solid-color cells, laid out like the backend strip writer.
inline bool writeStrip(const QString &path, int frameCount, int frameSize) {
    const int columns = stripColumns(frameCount);
    const int rows = (frameCount + columns - 1) / columns;
    QImage strip(columns * frameSize, rows * frameSize, QImage::Format_ARGB32);
    strip.fill(Qt::black);
    for (int index = 0; index < frameCount; ++index) {
        const int x = (index % columns) * frameSize;
        const int y = (index / columns) * frameSize;
        for (int row = 0; row < frameSize; ++row) {
            for (int col = 0; col < frameSize; ++col) {
                strip.setPixelColor(x + col, y + row, frameColor(index));
            }
        }
    }
    return strip.save(path, "PNG");
}

} // namespace preview_test
