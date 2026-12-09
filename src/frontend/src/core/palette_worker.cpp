#include "palette_worker.h"

#include "log_categories.h"
#include "median_cut.h"

#include <QFutureWatcher>
#include <QImageReader>
#include <QThreadPool>
#include <QtConcurrentRun>

// ============================
// Config
// ============================

namespace {

constexpr int kSampleSide = 64;
constexpr int kPaletteSize = 8;
constexpr int kDecodeThreads = 2;

} // namespace

// ============================
// Helpers
// ============================

namespace {

QThreadPool *decodePool() {
    static QThreadPool pool;
    pool.setMaxThreadCount(kDecodeThreads);
    return &pool;
}

QSize samplingSize(const QSize &original) {
    if (original.width() <= kSampleSide && original.height() <= kSampleSide) {
        return original;
    }
    return original.scaled(kSampleSide, kSampleSide, Qt::KeepAspectRatio);
}

QList<RgbColor> paletteFromImageFile(const QUrl &url) {
    if (url.isEmpty()) {
        return {};
    }
    if (!url.isLocalFile()) {
        return {};
    }
    QImageReader reader(url.toLocalFile());
    const QSize size = reader.size();
    if (!size.isValid()) {
        qCWarning(lcTheme) << "Cannot read theme image:" << url.toLocalFile() << reader.errorString();
        return {};
    }
    reader.setScaledSize(samplingSize(size));
    const QImage image = reader.read();
    if (image.isNull()) {
        qCWarning(lcTheme) << "Cannot decode theme image:" << url.toLocalFile() << reader.errorString();
        return {};
    }
    return medianCutPalette(image, kPaletteSize);
}

} // namespace

// ============================
// Main logic
// ============================

PaletteWorker::PaletteWorker(QObject *parent) : QObject(parent) {}

void PaletteWorker::request(const QUrl &url) {
    const quint64 generation = ++m_generation;
    if (m_future.isValid()) {
        m_future.cancel();
    }
    auto *watcher = new QFutureWatcher<QList<RgbColor>>(this);
    connect(watcher, &QFutureWatcher<QList<RgbColor>>::finished, this, [this, watcher, generation] {
        const QList<RgbColor> palette = watcher->future().isCanceled() ? QList<RgbColor>{} : watcher->result();
        watcher->deleteLater();
        if (generation == m_generation) {
            emit ready(palette);
        }
    });
    m_future = QtConcurrent::run(decodePool(), paletteFromImageFile, url);
    watcher->setFuture(m_future);
}

void PaletteWorker::cancel() {
    ++m_generation;
    if (m_future.isValid()) {
        m_future.cancel();
    }
}
