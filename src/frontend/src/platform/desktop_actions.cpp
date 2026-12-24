#include "desktop_actions.h"

#include "log_categories.h"

#include <QDesktopServices>
#include <QFileInfo>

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

bool DesktopActions::fileExists(const QString &path) const {
    return QFileInfo::exists(path);
}
