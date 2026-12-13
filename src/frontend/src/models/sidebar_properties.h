#pragma once

#include <QAbstractListModel>
#include <QJsonObject>
#include <QJsonValue>
#include <QList>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class BackendClient;

struct LabelParts {
    QString header;
    QString label;
    bool pureHeader = false;
};

struct PropertyItem {
    QString name;
    QString type;
    QString value;
    QString savedValue;
    bool hasSaved = false;
    double min = 0.0;
    double max = 1.0;
    double step = 0.01;
    QVariantList options;
    QString headerMarkdown;
    QString labelMarkdown;
    QString noteMarkdown;
    bool showRow = false;
    bool stacked = false;
};

LabelParts labelParts(const QString &name, const QString &description);
QList<PropertyItem> parseProperties(const QJsonObject &raw);

class WallpaperPropertyModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(bool hasSavedValues READ hasSavedValues NOTIFY savedChanged)
    Q_PROPERTY(QString wallpaperId READ wallpaperId NOTIFY wallpaperIdChanged)

  public:
    enum Role {
        NameRole = Qt::UserRole + 1,
        TypeRole,
        HeaderRole,
        LabelRole,
        NoteRole,
        ShowRowRole,
        StackedRole,
        ValueRole,
        HasSavedRole,
        MinRole,
        MaxRole,
        StepRole,
        OptionsRole,
    };

    explicit WallpaperPropertyModel(BackendClient *client, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const;
    bool loading() const;
    bool hasSavedValues() const;
    QString wallpaperId() const;

    Q_INVOKABLE void load(const QString &wallpaperId);
    Q_INVOKABLE void setValue(const QString &key, const QString &value);
    Q_INVOKABLE void resetValue(const QString &key);
    Q_INVOKABLE void resetAll();

  signals:
    void countChanged();
    void loadingChanged();
    void savedChanged();
    void wallpaperIdChanged();
    void errorOccurred(const QString &message);

  private:
    void handleConfig(quint64 request, const QJsonValue &result, const QString &error);
    void handleProperties(quint64 request, const QJsonValue &result, const QString &error);
    void finishLoad(quint64 request);
    void insertNextBatch(quint64 request);
    void scheduleNextBatch(quint64 request);
    void setLoading(bool loading);
    void applySaved();
    void reportFailure(const QString &method, const QString &error);

    BackendClient *m_client;
    QString m_wallpaperId;
    QList<PropertyItem> m_items;
    QVariantMap m_saved;
    QList<PropertyItem> m_pendingItems;
    bool m_loading = false;
    bool m_batchScheduled = false;
    quint64 m_requestSeq = 0;
    int m_pendingReplies = 0;
};
