#pragma once

#include <QAbstractListModel>
#include <QJsonValue>
#include <QList>
#include <QString>
#include <QStringList>
#include <QVariant>

class BackendClient;

struct ScreenItem {
    QString name;
    QString wallpaper;
};

class ScreenModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY screensChanged)
    Q_PROPERTY(QString selectedScreen READ selectedScreen WRITE setSelectedScreen NOTIFY selectedScreenChanged)
    Q_PROPERTY(bool cloneMode READ cloneMode NOTIFY modesChanged)
    Q_PROPERTY(bool spanMode READ spanMode NOTIFY modesChanged)

  public:
    enum Role {
        NameRole = Qt::UserRole + 1,
        WallpaperRole,
        SelectedRole,
    };

    explicit ScreenModel(BackendClient *client, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const;
    QString selectedScreen() const;
    void setSelectedScreen(const QString &name);
    bool cloneMode() const;
    bool spanMode() const;
    QStringList names() const;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void apply(const QString &id, const QString &targetScreen = QString());
    Q_INVOKABLE void toggleCloneMode(bool enabled, const QVariant &globalWallpaper = {});
    Q_INVOKABLE void toggleSpanMode(bool enabled, const QVariant &globalWallpaper = {});
    Q_INVOKABLE void clearAll();

  signals:
    void screensChanged();
    void selectedScreenChanged();
    void modesChanged();
    void errorOccurred(const QString &message);
    void applied(const QString &id, const QString &target);
    void applyFailed(const QString &id, const QString &target, const QString &error);

  private:
    void setScreens(QList<ScreenItem> screens);
    void setModes(bool clone, bool span);
    struct PendingApply;
    void applyToScreens(const QString &id, const QStringList &screens, const QString &target);
    void assign(const QStringList &targets, const QString &id);
    void reportFailure(const QString &method, const QString &error);
    void ensureSelection();

    BackendClient *m_client;
    QList<ScreenItem> m_screens;
    QString m_selectedScreen;
    bool m_cloneMode = false;
    bool m_spanMode = false;
};
