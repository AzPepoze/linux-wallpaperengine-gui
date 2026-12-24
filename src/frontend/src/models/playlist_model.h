#pragma once

#include <QAbstractListModel>
#include <QElapsedTimer>
#include <QJsonObject>
#include <QString>
#include <QStringList>
#include <QVariant>
#include <QVariantMap>

class BackendClient;

struct PlaylistItem {
    QString name;
    QStringList items;
    double intervalMinutes = 0;
};

class PlaylistModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY playlistsChanged)
    Q_PROPERTY(bool configMissing READ configMissing NOTIFY configMissingChanged)

  public:
    enum Role {
        NameRole = Qt::UserRole + 1,
        ItemsRole,
        CountRole,
    };

    explicit PlaylistModel(BackendClient *client, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const;
    bool configMissing() const;
    Q_INVOKABLE QVariantMap find(const QString &name) const;
    Q_INVOKABLE QString wallpaperIdFromItem(const QString &itemPath) const;
    Q_INVOKABLE QVariantList summaries() const;

    Q_INVOKABLE void reload();
    Q_INVOKABLE void create(const QString &name);
    Q_INVOKABLE void rename(const QString &oldName, const QString &newName);
    Q_INVOKABLE void remove(const QString &name);
    Q_INVOKABLE void setItems(const QString &name, const QStringList &items);
    Q_INVOKABLE void toggleWallpaper(const QString &playlistName, const QString &folderName, const QString &folderPath,
                                     const QString &file);
    Q_INVOKABLE void removeItem(const QString &name, int index);
    Q_INVOKABLE void start(const QString &name, double intervalMinutes, bool cloneMode, const QString &screen);
    Q_INVOKABLE void stop(bool cloneMode, const QString &screen);
    Q_INVOKABLE void updateInterval(const QString &name, double intervalMinutes, bool cloneMode, const QString &screen);
    Q_INVOKABLE void refreshStatus();

  signals:
    void playlistsChanged();
    void configMissingChanged();
    void statusChanged(const QVariantMap &status);
    void errorOccurred(const QString &message);
    void noticed(const QString &message, const QString &type);

  private:
    void fetchPlaylists();
    void clearPermanentFailure();
    void setPermanentFailure(bool failed);
    void setPlaylists(QList<PlaylistItem> playlists);
    void mutate(const char *method, const QJsonObject &params, const QString &failure);
    void mutateThen(const char *method, const QJsonObject &params, const QString &failure, const QString &notice);

    BackendClient *m_client;
    QList<PlaylistItem> m_playlists;
    QElapsedTimer m_permanentFailureClock;
    QString m_permanentFailureError;
    bool m_permanentFailure = false;
};
