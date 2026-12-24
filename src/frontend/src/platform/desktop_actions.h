#pragma once

#include <QObject>
#include <QString>
#include <QUrl>

// Resolves a user path the way the backend does: absolute stays, "~/x" and "x" are under home.
QString resolveUserPath(const QString &path, const QString &home);

// Walks up from the resolved path to the first existing folder (a file gives its folder).
QString nearestExistingFolder(const QString &path, const QString &home);

class DesktopActions : public QObject {
    Q_OBJECT

  public:
    explicit DesktopActions(QObject *parent = nullptr);

    Q_INVOKABLE bool openUrl(const QUrl &url) const;
    Q_INVOKABLE bool openPath(const QString &path) const;
    Q_INVOKABLE bool openNearestFolder(const QString &path) const;
    Q_INVOKABLE bool fileExists(const QString &path) const;
};
