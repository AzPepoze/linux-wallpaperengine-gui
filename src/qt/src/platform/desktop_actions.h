#pragma once

#include <QObject>
#include <QString>
#include <QUrl>

class DesktopActions : public QObject {
    Q_OBJECT

  public:
    explicit DesktopActions(QObject *parent = nullptr);

    Q_INVOKABLE bool openUrl(const QUrl &url) const;
    Q_INVOKABLE bool openPath(const QString &path) const;
    Q_INVOKABLE bool fileExists(const QString &path) const;
};
