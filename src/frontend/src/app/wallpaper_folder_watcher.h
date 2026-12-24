#pragma once

#include <QFileSystemWatcher>
#include <QFutureWatcher>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>

// Watches a wallpaper folder and its direct subfolders and emits changed() once per
// burst of filesystem activity, debounced like the old Electron watcher.
// Directory listing runs off the GUI thread; the watches are added back on it.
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
    void startCollect();
    void onCollected();

    QFileSystemWatcher m_watcher;
    QFutureWatcher<QStringList> m_collect;
    QTimer m_debounce;
    QTimer m_existenceTimer;
    QString m_path;
    QString m_collectingPath;
};
