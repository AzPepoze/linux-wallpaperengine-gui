#include "SteamItemMapper.h"

namespace lwpe_gui::steam {

QVariantMap toUiItem(const SteamItem& item)
{
    return QVariantMap {
        {"publishedfileid", QString::number(item.publishedFileId)},
        {"result", 1},
        {"title", item.title},
        {"description", item.description},
        {"tags", item.tags},
        {"image", item.previewUrl},
        {"preview_url", item.previewUrl},
        {"time_created", item.timeCreated},
        {"time_updated", item.timeUpdated},
        {"subscriptions", item.numSubscriptions},
        {"favorites", item.numFavorites},
        {"views", item.numUniqueWebsiteViews},
        {"creator", QString::number(item.ownerSteamId)},
        {"author", QString::number(item.ownerSteamId)},
        {"steamid_owner", QString::number(item.ownerSteamId)},
        {"file_size", item.fileSize},
        {"fileSize", item.fileSize},
        {"numUpvotes", item.numUpvotes},
    };
}

QVariantList toUiItems(const QList<SteamItem>& items)
{
    QVariantList list;
    list.reserve(items.size());
    for (const SteamItem& item : items) {
        list.append(toUiItem(item));
    }
    return list;
}

QVariant toUiItemOrNull(const std::optional<SteamItem>& item) { return item ? QVariant(toUiItem(*item)) : QVariant(); }

QVariantMap toUiQueryResult(const SteamPage& page)
{
    return QVariantMap {
        {"items", toUiItems(page.items)},
        {"total", page.totalResults},
        {"nextCursor", page.nextCursor},
    };
}

QVariant toUiDownloadInfo(const std::optional<SteamDownloadInfo>& info)
{
    if (!info) {
        return QVariant();
    }
    return QVariantMap {
        {"current", QString::number(info->current)},
        {"total", QString::number(info->total)},
    };
}

QVariant toUiInstallInfo(const std::optional<SteamInstallInfo>& info)
{
    if (!info) {
        return QVariant();
    }
    return QVariantMap {
        {"folder", info->folder},
        {"sizeOnDisk", QString::number(info->sizeOnDisk)},
        {"timestamp", info->timestamp},
    };
}

std::optional<quint64> parseItemId(const QString& fileId)
{
    bool ok = false;
    const quint64 id = fileId.toULongLong(&ok);
    if (!ok) {
        return std::nullopt;
    }
    return id;
}

std::optional<QList<quint64>> parseItemIds(const QStringList& fileIds)
{
    QList<quint64> ids;
    ids.reserve(fileIds.size());
    for (const QString& fileId : fileIds) {
        const std::optional<quint64> id = parseItemId(fileId);
        if (!id) {
            return std::nullopt;
        }
        ids.append(*id);
    }
    return ids;
}

} // namespace lwpe_gui::steam
