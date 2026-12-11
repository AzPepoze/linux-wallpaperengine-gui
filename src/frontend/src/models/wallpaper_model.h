#pragma once

#include <QAbstractListModel>
#include <QJsonObject>
#include <QJsonValue>
#include <QList>
#include <QString>
#include <QStringList>

class BackendClient;

struct WallpaperItem {
    QString id;
    QString title;
    QString previewPath;
    QString thumbPath;
    QString stripPath;
    QString posterPath;
    int stripFrameWidth = 0;
    int stripFrameHeight = 0;
    int stripCols = 0;
    int stripFrameCount = 0;
    int stripFrameDurationMs = 0;
    int stripLoopCount = 0;
    QString folderPath;
    QString description;
    QString file;
    QString version;
    QString workshopId;
    QString type;
    QString contentRating;
    QStringList tags;
    qint64 installDate = 0;
    qint64 folderSize = 0;
    bool approved = false;
    bool isWorkshop = false;
};

class WallpaperModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(QString activeId READ activeId WRITE setActiveId NOTIFY activeIdChanged)
    Q_PROPERTY(bool workshopPathValid READ workshopPathValid NOTIFY pathsChanged)
    Q_PROPERTY(bool wallpaperEnginePathValid READ wallpaperEnginePathValid NOTIFY pathsChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString error READ error NOTIFY loadingChanged)

  public:
    enum Role {
        IdRole = Qt::UserRole + 1,
        TitleRole,
        PreviewRole,
        ActiveRole,
        TagsRole,
        TypeRole,
        ContentRatingRole,
        ApprovedRole,
        WorkshopRole,
        InstallDateRole,
        FolderPathRole,
        PreviewIsThumbRole,
        PosterRole,
        StripRole,
        StripFrameWidthRole,
        StripFrameHeightRole,
        StripColsRole,
        StripFrameCountRole,
        StripFrameDurationMsRole,
        StripLoopCountRole,
        DescriptionRole,
        FileRole,
        VersionRole,
        WorkshopIdRole,
        FolderSizeRole,
    };

    WallpaperModel(BackendClient *client, int thumbSize, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const;
    const WallpaperItem *itemAt(int row) const;
    QString activeId() const;
    void setActiveId(const QString &id);
    bool workshopPathValid() const;
    bool wallpaperEnginePathValid() const;
    bool loading() const;
    QString error() const;

    Q_INVOKABLE void reload();
    Q_INVOKABLE QString titleFor(const QString &id) const;
    Q_INVOKABLE void loadFolderSize(const QString &id);

  signals:
    void countChanged();
    void activeIdChanged();
    void pathsChanged();
    void loadingChanged();

  private:
    void resetStream();
    void resetRows(QList<WallpaperItem> rows);
    void insertNextBatch();
    void scheduleNextBatch();
    void handleEvent(const QString &method, const QJsonValue &params);
    void handleWallpapersBatch(const QJsonObject &payload);
    void applyThumbnail(const QString &id, const QJsonObject &payload);
    void applyThumbnailTo(WallpaperItem &item, const QJsonObject &payload);
    void applyFolderSize(const QString &id, qint64 size);
    void setLoadState(bool loading, const QString &error);

    BackendClient *m_client;
    int m_thumbSize;
    QList<WallpaperItem> m_items;
    QList<WallpaperItem> m_pendingItems;
    int m_loadGeneration = 0;
    int m_reloadGeneration = 0;
    int m_streamId = 0;
    bool m_streamDone = false;
    bool m_insertScheduled = false;
    // True while a reload streams into the off-screen pending list; the rows swap in at done.
    bool m_refreshing = false;
    QString m_streamError;
    QString m_activeId;
    bool m_workshopPathValid = true;
    bool m_wallpaperEnginePathValid = true;
    bool m_loading = true;
    QString m_error;
};
