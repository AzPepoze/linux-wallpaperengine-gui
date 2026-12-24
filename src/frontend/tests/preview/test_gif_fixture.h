#pragma once

#include <QByteArray>
#include <QFile>
#include <QString>

// ============================
// Helpers
// ============================

namespace preview_test {

constexpr int kGifFrameCount = 3;
constexpr int kGifFrameSize = 16;

// 16x16 GIFs, solid red/green/blue frames. The looping one delays 100/300/500 ms and loops forever;
// the once one carries loop count 1; the no-loop one has two 100/200 ms frames and no loop extension;
// the slow ones delay 10000 ms per frame and play red/green/blue or blue/green/red.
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

inline QByteArray slowGifBytes() {
    return QByteArray::fromBase64(
        "R0lGODlhEAAQAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQA6AMAACwAAAAAEAAQAAAIHQABCBxIsKDBgwgTKlzIsKH"
        "DhxAjSpxIsaLFgQEBACH5BAHoAwEALAAAAAAQABAAgQD/"
        "AAAAAAAAAAAAAAgdAAEIHEiwoMGDCBMqXMiwocOHECNKnEixosWBAQEAIfkEAegDAQAs"
        "AAAAABAAEACBAAD/AAAAAAAAAAAACB0AAQgcSLCgwYMIEypcyLChw4cQI0qcSLGixYEBAQA7");
}

inline QByteArray slowOtherGifBytes() {
    return QByteArray::fromBase64(
        "R0lGODlhEAAQAIEAAAAA/wAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQA6AMAACwAAAAAEAAQAAAIHQABCBxIsKDBgwgTKlzIsKH"
        "DhxAjSpxIsaLFgQEBACH5BAHoAwEALAAAAAAQABAAgQD/"
        "AAAAAAAAAAAAAAgdAAEIHEiwoMGDCBMqXMiwocOHECNKnEixosWBAQEAIfkEAegDAQAs"
        "AAAAABAAEACB/wAAAAAAAAAAAAAACB0AAQgcSLCgwYMIEypcyLChw4cQI0qcSLGixYEBAQA7");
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

inline bool writeSlowGif(const QString &path) {
    return writeGif(path, slowGifBytes());
}

inline bool writeSlowOtherGif(const QString &path) {
    return writeGif(path, slowOtherGifBytes());
}

} // namespace preview_test
