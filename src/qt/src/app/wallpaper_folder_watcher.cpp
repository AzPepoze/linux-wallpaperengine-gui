#include "wallpaper_folder_watcher.h"

#include <QDir>
#include <QDirIterator>
#include <QFileInfo>

// ============================
// Config
// ============================

namespace {

constexpr int kDebounceMs = 500;
constexpr int kExistenceRetryMs = 1000;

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
}

void WallpaperFolderWatcher::setPath(const QString &path) {
    m_path = path;
    rewatch();
}

void WallpaperFolderWatcher::rewatch() {
    m_watcher.removePaths(m_watcher.directories());
    if (!m_path.isEmpty() && QDir(m_path).exists()) {
        m_existenceTimer.stop();
        for (const QString &directory : collectDirectories()) {
            m_watcher.addPath(directory);
        }
    } else if (!m_path.isEmpty()) {
        m_existenceTimer.start();
    }
}

QStringList WallpaperFolderWatcher::collectDirectories() const {
    QStringList directories{m_path};
    QDirIterator iterator(m_path, {QDir::AllDirs | QDir::NoDotAndDotDot}, QDirIterator::Subdirectories);
    while (iterator.hasNext()) {
        const QString entry = iterator.next();
        if (QFileInfo(entry).isDir()) {
            directories << entry;
        }
    }
    return directories;
}
