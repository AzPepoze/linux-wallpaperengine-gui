#include "network_factory.h"

#include "log_categories.h"
#include "network_trace.h"

#include <QDir>
#include <QNetworkAccessManager>
#include <QNetworkDiskCache>
#include <QStandardPaths>

// ============================
// Config
// ============================

namespace {

constexpr qint64 kDiskCacheMaxBytes = 100LL * 1024 * 1024;
constexpr char kCacheSubdirectory[] = "linux-wallpaperengine-gui/net";

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString diskCacheDirectory() {
    const QString cacheRoot = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation);
    return QDir(cacheRoot).filePath(QString::fromLatin1(kCacheSubdirectory));
}

QNetworkDiskCache *createDiskCache(QObject *parent) {
    auto *cache = new QNetworkDiskCache(parent);
    cache->setCacheDirectory(diskCacheDirectory());
    cache->setMaximumCacheSize(kDiskCacheMaxBytes);
    qCDebug(lcNetwork) << "Image disk cache at" << cache->cacheDirectory();
    if (imageTraceEnabled()) {
        traceDiskCache(cache);
    }
    return cache;
}

QNetworkAccessManager *createManager(QObject *parent) {
    if (imageTraceEnabled()) {
        return new TraceNetworkAccessManager(parent);
    }
    return new QNetworkAccessManager(parent);
}

} // namespace

// ============================
// Main logic
// ============================

QNetworkAccessManager *NetworkFactory::create(QObject *parent) {
    QNetworkAccessManager *manager = createManager(parent);
    manager->setCache(createDiskCache(manager));
    return manager;
}
