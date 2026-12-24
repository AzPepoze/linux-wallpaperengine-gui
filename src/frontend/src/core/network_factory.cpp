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

QString diskCacheDirectory(const QString &cacheRoot) {
    return QDir(cacheRoot).filePath(QString::fromLatin1(kCacheSubdirectory));
}

QNetworkDiskCache *createDiskCache(QObject *parent, const QString &cacheRoot) {
    auto *cache = new QNetworkDiskCache(parent);
    cache->setCacheDirectory(diskCacheDirectory(cacheRoot));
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

// Read once on the main thread: a later HOME change (see SteamworksAdapter) must not move the cache.
NetworkFactory::NetworkFactory()
    : m_cacheRoot(QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)) {
}

QNetworkAccessManager *NetworkFactory::create(QObject *parent) {
    QNetworkAccessManager *manager = createManager(parent);
    manager->setCache(createDiskCache(manager, m_cacheRoot));
    return manager;
}
