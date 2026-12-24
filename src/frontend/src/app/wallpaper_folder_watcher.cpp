#include "wallpaper_folder_watcher.h"

#include <QDir>
#include <QFutureWatcher>
#include <QtConcurrentRun>

// ============================
// Config
// ============================

namespace {

constexpr int kDebounceMs = 500;
constexpr int kExistenceRetryMs = 1000;

// ============================
// Helpers
// ============================

QStringList collectSubdirectories(const QString &root) {
    QStringList directories;
    const QDir dir(root);
    for (const QString &name : dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        directories << dir.filePath(name);
    }
    return directories;
}

} // namespace

// ============================
// Main logic
// ============================

WallpaperFolderWatcher::WallpaperFolderWatcher(QObject *parent)
    : QObject(parent), m_debounce(this), m_existenceTimer(this) {
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(kDebounceMs);
    connect(&m_debounce, &QTimer::timeout, this, [this] {
        rewatch();
        emit changed();
    });
    m_existenceTimer.setInterval(kExistenceRetryMs);
    connect(&m_existenceTimer, &QTimer::timeout, this, [this] {
        if (QDir(m_path).exists()) {
            m_existenceTimer.stop();
            rewatch();
            emit changed();
        }
    });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_collect, &QFutureWatcher<QStringList>::finished, this, [this] { onCollected(); });
}

void WallpaperFolderWatcher::setPath(const QString &path) {
    m_path = path;
    rewatch();
}

void WallpaperFolderWatcher::rewatch() {
    const QStringList watched = m_watcher.directories();
    if (!watched.isEmpty()) {
        m_watcher.removePaths(watched);
    }
    if (!m_path.isEmpty() && QDir(m_path).exists()) {
        m_existenceTimer.stop();
        m_watcher.addPath(m_path);
        startCollect();
    } else if (!m_path.isEmpty()) {
        m_existenceTimer.start();
    }
}

void WallpaperFolderWatcher::startCollect() {
    m_collectingPath = m_path;
    m_collect.setFuture(QtConcurrent::run(collectSubdirectories, m_path));
}

void WallpaperFolderWatcher::onCollected() {
    if (m_collectingPath != m_path) {
        return;
    }
    const QStringList subdirectories = m_collect.result();
    if (!subdirectories.isEmpty()) {
        m_watcher.addPaths(subdirectories);
    }
}
