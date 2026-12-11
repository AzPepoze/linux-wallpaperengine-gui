#pragma once

#include "SteamConstants.h"

#include <QList>
#include <QString>
#include <QStringList>
#include <QtGlobal>

#include <functional>
#include <utility>

namespace lwpe_gui::steam {

struct SteamItem {
    quint64 publishedFileId = 0;
    QString title;
    QString description;
    QString previewUrl;
    quint64 ownerSteamId = 0;
    QStringList tags;
    qint64 timeCreated = 0;
    qint64 timeUpdated = 0;
    quint64 numSubscriptions = 0;
    quint64 numFavorites = 0;
    quint64 numUniqueWebsiteViews = 0;
    quint64 fileSize = 0;
    quint64 numUpvotes = 0;
};

struct SteamTagFilter {
    QStringList requiredTags;
    QStringList excludedTags;
    bool matchAnyTag = true;
    QString searchText;
};

struct SteamQuery {
    int page = kFirstPage;
    quint32 queryType = kDefaultQueryType;
    quint32 itemType = kDefaultItemType;
    SteamTagFilter filter;
    QString cursor;
};

struct SteamPage {
    QList<SteamItem> items;
    quint64 totalResults = 0;
    QString nextCursor {};
};

struct SteamDownloadInfo {
    quint64 current = 0;
    quint64 total = 0;
};

struct SteamInstallInfo {
    QString folder;
    quint64 sizeOnDisk = 0;
    qint64 timestamp = 0;
};

template <typename T>
struct SteamResult {
    T value {};
    QString error;

    bool ok() const { return error.isEmpty(); }
};

template <typename T>
using ResultCallback = std::function<void(SteamResult<T>)>;

template <typename T>
SteamResult<T> okResult(T value)
{
    return SteamResult<T> {std::move(value), {}};
}

template <typename T>
SteamResult<T> failedResult(const QString& error)
{
    return SteamResult<T> {T {}, error};
}

} // namespace lwpe_gui::steam
