#include "workshop_model.h"

#include <QVariantMap>

#include <algorithm>

// ============================
// Config
// ============================

namespace {

constexpr int kDefaultItemsPerPage = 50;
constexpr int kResultSuccess = 1;
constexpr char kUnknownTitle[] = "Unknown";

} // namespace

// ============================
// Helpers
// ============================

namespace {

bool isValidItem(const QVariantMap &raw) {
    return raw.value(QStringLiteral("result")).toInt() == kResultSuccess
           && !raw.value(QStringLiteral("title")).toString().isEmpty()
           && !raw.value(QStringLiteral("publishedfileid")).toString().isEmpty();
}

QStringList tagNames(const QVariant &value) {
    QStringList names;
    for (const QVariant &tag : value.toList()) {
        if (tag.typeId() == QMetaType::QString) {
            names.append(tag.toString());
            continue;
        }
        const QString displayName = tag.toMap().value(QStringLiteral("display_name")).toString();
        names.append(displayName);
    }
    return names;
}

WorkshopItem toItem(const QVariantMap &raw) {
    WorkshopItem item;
    item.fileId = raw.value(QStringLiteral("publishedfileid")).toString();
    item.title = raw.value(QStringLiteral("title")).toString();
    if (item.title.isEmpty()) {
        item.title = QString::fromLatin1(kUnknownTitle);
    }
    item.description = raw.value(QStringLiteral("description")).toString();
    const QString preview = raw.value(QStringLiteral("preview_url")).toString();
    item.previewUrl = preview.isEmpty() ? raw.value(QStringLiteral("image")).toString() : preview;
    item.tags = tagNames(raw.value(QStringLiteral("tags")));
    item.subscriptions = raw.value(QStringLiteral("subscriptions")).toULongLong();
    item.views = raw.value(QStringLiteral("views")).toULongLong();
    item.timeCreated = raw.value(QStringLiteral("time_created")).toLongLong();
    item.timeUpdated = raw.value(QStringLiteral("time_updated")).toLongLong();
    item.favorites = raw.value(QStringLiteral("favorites")).toULongLong();
    item.author = raw.value(QStringLiteral("creator")).toString();
    if (item.author.isEmpty()) {
        item.author = raw.value(QStringLiteral("author")).toString();
    }
    if (item.author.isEmpty()) {
        item.author = raw.value(QStringLiteral("steamid_owner")).toString();
    }
    item.fileSize = raw.value(QStringLiteral("file_size")).toULongLong();
    if (item.fileSize == 0) {
        item.fileSize = raw.value(QStringLiteral("fileSize")).toULongLong();
    }
    item.numUpvotes = raw.value(QStringLiteral("numUpvotes")).toULongLong();
    if (item.numUpvotes == 0) {
        item.numUpvotes = raw.value(QStringLiteral("votes_up")).toULongLong();
    }
    return item;
}

int pagesFor(int total, int perPage) {
    return std::max(1, (std::max(total, 1) + perPage - 1) / perPage);
}

} // namespace

// ============================
// Main logic
// ============================

WorkshopModel::WorkshopModel(QObject *parent) : QAbstractListModel(parent) {}

int WorkshopModel::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : m_items.size();
}

QVariant WorkshopModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_items.size()) {
        return {};
    }
    const WorkshopItem &item = m_items.at(index.row());
    switch (role) {
    case FileIdRole:
        return item.fileId;
    case TitleRole:
        return item.title;
    case DescriptionRole:
        return item.description;
    case PreviewRole:
        return item.previewUrl;
    case TagsRole:
        return item.tags;
    case SubscriptionsRole:
        return QVariant::fromValue(item.subscriptions);
    case ViewsRole:
        return QVariant::fromValue(item.views);
    case ApprovedRole:
        return item.tags.contains(QStringLiteral("Approved"));
    case TimeCreatedRole:
        return QVariant::fromValue(item.timeCreated);
    case TimeUpdatedRole:
        return QVariant::fromValue(item.timeUpdated);
    case FavoritesRole:
        return QVariant::fromValue(item.favorites);
    case AuthorRole:
        return item.author;
    case FileSizeRole:
        return QVariant::fromValue(item.fileSize);
    case NumUpvotesRole:
        return QVariant::fromValue(item.numUpvotes);
    default:
        return {};
    }
}

QHash<int, QByteArray> WorkshopModel::roleNames() const {
    return {
        {FileIdRole, "fileId"},
        {TitleRole, "title"},
        {DescriptionRole, "description"},
        {PreviewRole, "previewUrl"},
        {TagsRole, "tags"},
        {SubscriptionsRole, "subscriptions"},
        {ViewsRole, "views"},
        {ApprovedRole, "approved"},
        {TimeCreatedRole, "timeCreated"},
        {TimeUpdatedRole, "timeUpdated"},
        {FavoritesRole, "favorites"},
        {AuthorRole, "author"},
        {FileSizeRole, "fileSize"},
        {NumUpvotesRole, "numUpvotes"},
    };
}

int WorkshopModel::count() const {
    return m_items.size();
}

int WorkshopModel::page() const {
    return m_page;
}

int WorkshopModel::itemsPerPage() const {
    return m_itemsPerPage;
}

void WorkshopModel::setItemsPerPage(int itemsPerPage) {
    const int perPage = itemsPerPage > 0 ? itemsPerPage : kDefaultItemsPerPage;
    if (perPage == m_itemsPerPage) {
        return;
    }
    m_itemsPerPage = perPage;
    emit pagingChanged();
}

int WorkshopModel::totalItems() const {
    return m_totalItems;
}

int WorkshopModel::pageCount() const {
    return pagesFor(m_totalItems, m_itemsPerPage);
}

bool WorkshopModel::hasMore() const {
    return m_totalItems > m_page * m_itemsPerPage;
}

void WorkshopModel::setResults(const QVariantList &rawItems, qint64 total, bool append) {
    QList<WorkshopItem> items;
    for (const QVariant &raw : rawItems) {
        const QVariantMap map = raw.toMap();
        if (isValidItem(map)) {
            items.append(toItem(map));
        }
    }

    const int first = append ? m_items.size() : 0;
    if (!append) {
        beginResetModel();
        m_items.clear();
    } else if (!items.isEmpty()) {
        beginInsertRows({}, first, first + items.size() - 1);
    }
    m_items.append(items);
    if (!append) {
        endResetModel();
    } else if (!items.isEmpty()) {
        endInsertRows();
    }

    m_totalItems = static_cast<int>(total);
    emit countChanged();
    emit pagingChanged();
}

void WorkshopModel::setPage(int page) {
    const int next = std::max(1, page);
    if (next == m_page) {
        return;
    }
    m_page = next;
    emit pagingChanged();
}

void WorkshopModel::clear() {
    beginResetModel();
    m_items.clear();
    endResetModel();
    m_totalItems = 0;
    emit countChanged();
    emit pagingChanged();
}
