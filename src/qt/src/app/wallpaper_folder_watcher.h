#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>

// Watches a wallpaper folder tree recursively and emits changed() once per
// burst of filesystem activity, debounced like the old Electron watcher.
class WallpaperFolderWatcher : public QObject {
    Q_OBJECT

  public:
    explicit WallpaperFolderWatcher(QObject *parent = nullptr);

    void setPath(const QString &path);
    QString path() const { return m_path; }

  signals:
    void changed();

  private:
    void rewatch();
    QStringList collectDirectories() const;

    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
    QTimer m_existenceTimer;
    QString m_path;
};
