#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QList>
#include <QString>
#include <QStringList>

class BackendClient;

struct WallpaperItem
{
    QString id;
    QString title;
    QString preview;
    bool selected = false;
};

class WallpaperModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    enum Role {
        IdRole = Qt::UserRole + 1,
        TitleRole,
        PreviewRole,
        SelectedRole,
    };

    explicit WallpaperModel(BackendClient *client, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const;

    Q_INVOKABLE void reload();
    Q_INVOKABLE void apply(const QString &id);

signals:
    void countChanged();

private:
    void setItems(QList<WallpaperItem> items);
    void applyToScreens(const QString &id, const QStringList &screens);
    void saveScreenWallpapers(const QString &id, const QStringList &screens, const QJsonObject &config);
    void runApplyWallpapers(const QString &id);
    void markSelected(const QString &id);

    BackendClient *m_client;
    QList<WallpaperItem> m_items;
};
