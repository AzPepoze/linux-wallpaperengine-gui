#pragma once

#include "SteamTypes.h"

#include <QVariantMap>

namespace lwpe_gui::steam {

struct SteamQueryOptions {
    int page = kFirstPage;
    int pageSize = kDefaultPageSize;
    quint32 queryType = kDefaultQueryType;
    quint32 itemType = kDefaultItemType;
    SteamTagFilter filter;

    int steamPagesPerPage() const { return (pageSize + kSteamPageSize - 1) / kSteamPageSize; }
    int startingSteamPage() const { return (page - 1) * steamPagesPerPage() + 1; }
};

SteamQueryOptions parseQueryOptions(const QVariantMap& raw);

} // namespace lwpe_gui::steam
