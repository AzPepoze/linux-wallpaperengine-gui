#pragma once

#include <QAbstractListModel>
#include <QStringList>
#include <QVariantList>

struct WorkshopItem {
    QString fileId;
    QString title;
    QString description;
    QString previewUrl;
    QStringList tags;
    quint64 subscriptions = 0;
    quint64 views = 0;
    qint64 timeCreated = 0;
    qint64 timeUpdated = 0;
    quint64 favorites = 0;
    QString author;
    quint64 fileSize = 0;
    quint64 numUpvotes = 0;
};

class WorkshopModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int page READ page NOTIFY pagingChanged)
    Q_PROPERTY(int itemsPerPage READ itemsPerPage WRITE setItemsPerPage NOTIFY pagingChanged)
    Q_PROPERTY(int totalItems READ totalItems NOTIFY pagingChanged)
    Q_PROPERTY(int pageCount READ pageCount NOTIFY pagingChanged)
    Q_PROPERTY(bool hasMore READ hasMore NOTIFY pagingChanged)

  public:
    enum Role {
        FileIdRole = Qt::UserRole + 1,
        TitleRole,
        DescriptionRole,
        PreviewRole,
        TagsRole,
        SubscriptionsRole,
        ViewsRole,
        ApprovedRole,
        TimeCreatedRole,
        TimeUpdatedRole,
        FavoritesRole,
        AuthorRole,
        FileSizeRole,
        NumUpvotesRole,
    };

    explicit WorkshopModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const;
    int page() const;
    int itemsPerPage() const;
    void setItemsPerPage(int itemsPerPage);
    int totalItems() const;
    int pageCount() const;
    bool hasMore() const;

    // Replaces the rows, or adds them to the end when append is true. Invalid items are skipped.
    Q_INVOKABLE void setResults(const QVariantList &rawItems, qint64 total, bool append);
    Q_INVOKABLE void setPage(int page);
    Q_INVOKABLE void clear();

  signals:
    void countChanged();
    void pagingChanged();

  private:
    QList<WorkshopItem> m_items;
    int m_page = 1;
    int m_itemsPerPage = 50;
    int m_totalItems = 0;
};
