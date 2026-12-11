#pragma once

#include <QByteArray>
#include <QColor>
#include <QFile>
#include <QImage>
#include <QString>

// ============================
// Helpers
// ============================

namespace preview_test {

constexpr int kFrameSize = 256;
constexpr int kLongStripFrames = 40;
constexpr int kLongStripFrameMs = 20;
constexpr int kGifFrameCount = 3;
constexpr int kGifFrameSize = 16;
constexpr int kWideFrameWidth = 256;
constexpr int kWideFrameHeight = 144;
constexpr int kBandFrameCount = 3;
constexpr int kBandHueStep = 120;
constexpr int kBandFirstHue = 0;
constexpr int kBandOtherHue = 60;

// 16x16 GIFs, solid red/green/blue frames. The looping one delays 100/300/500 ms and loops forever;
// the once one carries loop count 1; the no-loop one has two 100/200 ms frames and no loop extension.
inline QByteArray animatedGifBytes() {
    return QByteArray::fromBase64(
        "R0lGODlhEAAQAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQACgAAACwAAAAAEAAQAAAIHQABCBxIsKDBgwgTKlzIsKH"
        "DhxAjSpxIsaLFgQEBACH5BAEeAAEALAAAAAAQABAAgQD/"
        "AAAAAAAAAAAAAAgdAAEIHEiwoMGDCBMqXMiwocOHECNKnEixosWBAQEAIfkEATIAAQAs"
        "AAAAABAAEACBAAD/AAAAAAAAAAAACB0AAQgcSLCgwYMIEypcyLChw4cQI0qcSLGixYEBAQA7");
}

inline QByteArray onceGifBytes() {
    return QByteArray::fromBase64(
        "R0lGODlhEAAQAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEBAAAh+QQACgAAACwAAAAAEAAQAAAIHQABCBxIsKDBgwgTKlzIsKH"
        "DhxAjSpxIsaLFgQEBACH5BAEeAAEALAAAAAAQABAAgQD/"
        "AAAAAAAAAAAAAAgdAAEIHEiwoMGDCBMqXMiwocOHECNKnEixosWBAQEAIfkEATIAAQAs"
        "AAAAABAAEACBAAD/AAAAAAAAAAAACB0AAQgcSLCgwYMIEypcyLChw4cQI0qcSLGixYEBAQA7");
}

inline QByteArray noLoopGifBytes() {
    return QByteArray::fromBase64("R0lGODlhEAAQAIEAAP8AAAAAAAAAAAAAACH5BAAKAAAALAAAAAAQABAAAAgdAAEIHEiwoMGDCBMqXMiwocOH"
                                  "ECNKnEixosWBAQEAIfkEARQAAQAs"
                                  "AAAAABAAEACBAP8AAAAAAAAAAAAACB0AAQgcSLCgwYMIEypcyLChw4cQI0qcSLGixYEBAQA7");
}

inline bool writeGif(const QString &path, const QByteArray &bytes) {
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }
    return file.write(bytes) == bytes.size();
}

inline bool writeAnimatedGif(const QString &path) {
    return writeGif(path, animatedGifBytes());
}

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

inline QColor bandColor(int x, int frameWidth, int firstHue, int frameIndex) {
    const int third = qMin(x * 3 / frameWidth, 2);
    const int hue = (firstHue + third * kBandHueStep + frameIndex * kBandHueStep) % 360;
    return QColor::fromHsv(hue, 255, 255);
}

inline bool writeBandImage(const QString &path, int frameWidth, int frameHeight, int firstHue) {
    QImage image(frameWidth, frameHeight, QImage::Format_ARGB32);
    for (int x = 0; x < frameWidth; ++x) {
        const QColor color = bandColor(x, frameWidth, firstHue, 0);
        for (int y = 0; y < frameHeight; ++y) {
            image.setPixelColor(x, y, color);
        }
    }
    return image.save(path, "PNG");
}

// Writes a PNG grid of band-pattern frames, laid out like the backend strip writer.
inline bool writeBandStrip(const QString &path, int frameCount, int frameWidth, int frameHeight, int firstHue) {
    const int columns = stripColumns(frameCount);
    const int rows = (frameCount + columns - 1) / columns;
    QImage strip(columns * frameWidth, rows * frameHeight, QImage::Format_ARGB32);
    strip.fill(Qt::black);
    for (int index = 0; index < frameCount; ++index) {
        const int originX = (index % columns) * frameWidth;
        const int originY = (index / columns) * frameHeight;
        for (int x = 0; x < frameWidth; ++x) {
            const QColor color = bandColor(x, frameWidth, firstHue, index);
            for (int y = 0; y < frameHeight; ++y) {
                strip.setPixelColor(originX + x, originY + y, color);
            }
        }
    }
    return strip.save(path, "PNG");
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
