#include "desktop_actions.h"

#include "log_categories.h"

#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>

// ============================
// Config
// ============================

namespace {

const QString kHomePrefix = QStringLiteral("~/");

} // namespace

// ============================
// Helpers
// ============================

QString resolveUserPath(const QString &path, const QString &home) {
    if (path.isEmpty()) {
        return {};
    }
    if (QDir::isAbsolutePath(path)) {
        return QDir::cleanPath(path);
    }
    if (path.startsWith(kHomePrefix)) {
        return QDir::cleanPath(QDir(home).filePath(path.mid(kHomePrefix.size())));
    }
    return QDir::cleanPath(QDir(home).filePath(path));
}

QString nearestExistingFolder(const QString &path, const QString &home) {
    QString current = resolveUserPath(path, home);
    while (!current.isEmpty()) {
        const QFileInfo info(current);
        if (info.isDir()) {
            return info.absoluteFilePath();
        }
        if (info.isFile()) {
            return info.absolutePath();
        }
        const QString parent = info.absolutePath();
        if (parent == current) {
            return {};
        }
        current = parent;
    }
    return {};
}

// ============================
// Main logic
// ============================

DesktopActions::DesktopActions(QObject *parent) : QObject(parent) {}

bool DesktopActions::openUrl(const QUrl &url) const {
    if (QDesktopServices::openUrl(url)) {
        return true;
    }
    qCWarning(lcDesktop) << "Cannot open URL:" << url;
    return false;
}

bool DesktopActions::openPath(const QString &path) const {
    return openUrl(QUrl::fromLocalFile(path));
}

bool DesktopActions::openNearestFolder(const QString &path) const {
    if (path.isEmpty()) {
        return false;
    }
    const QString folder = nearestExistingFolder(path, QDir::homePath());
    if (folder.isEmpty()) {
        return false;
    }
    return openPath(folder);
}

bool DesktopActions::fileExists(const QString &path) const {
    return QFileInfo::exists(path);
}
