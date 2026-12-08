#include "network_factory.h"

#include "log_categories.h"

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
    return cache;
}

} // namespace

// ============================
// Main logic
// ============================

QNetworkAccessManager *NetworkFactory::create(QObject *parent) {
    auto *manager = new QNetworkAccessManager(parent);
    manager->setCache(createDiskCache(manager));
    return manager;
}
