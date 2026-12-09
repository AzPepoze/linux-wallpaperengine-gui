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

// 16x16 GIFs, solid red/green/blue frames. The looping one delays 100/300/500 ms and loops forever;
// the once one carries loop count 1; the no-loop one has two 100/200 ms frames and no loop extension.
inline QByteArray animatedGifBytes() {
    return QByteArray::fromBase64(
        "R0lGODlhEAAQAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQACgAAACwAAAAAEAAQAAAIHQABCBxIsKDBgwgTKlzIsKH"
        "DhxAjSpxIsaLFgQEBACH5BAEeAAEALAAAAAAQABAAgQD/AAAAAAAAAAAAAAgdAAEIHEiwoMGDCBMqXMiwocOHECNKnEixosWBAQEAIfkEATIAAQAs"
        "AAAAABAAEACBAAD/AAAAAAAAAAAACB0AAQgcSLCgwYMIEypcyLChw4cQI0qcSLGixYEBAQA7");
}

inline QByteArray onceGifBytes() {
    return QByteArray::fromBase64(
        "R0lGODlhEAAQAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEBAAAh+QQACgAAACwAAAAAEAAQAAAIHQABCBxIsKDBgwgTKlzIsKH"
        "DhxAjSpxIsaLFgQEBACH5BAEeAAEALAAAAAAQABAAgQD/AAAAAAAAAAAAAAgdAAEIHEiwoMGDCBMqXMiwocOHECNKnEixosWBAQEAIfkEATIAAQAs"
        "AAAAABAAEACBAAD/AAAAAAAAAAAACB0AAQgcSLCgwYMIEypcyLChw4cQI0qcSLGixYEBAQA7");
}

inline QByteArray noLoopGifBytes() {
    return QByteArray::fromBase64(
        "R0lGODlhEAAQAIEAAP8AAAAAAAAAAAAAACH5BAAKAAAALAAAAAAQABAAAAgdAAEIHEiwoMGDCBMqXMiwocOHECNKnEixosWBAQEAIfkEARQAAQAs"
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
