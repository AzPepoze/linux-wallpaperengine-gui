#include "SteamQueryOptions.h"

#include <algorithm>

namespace lwpe_gui::steam {

namespace {

    constexpr char kPageKey[] = "page";
    constexpr char kPageSizeKey[] = "numperpage";
    constexpr char kQueryTypeKey[] = "query_type";
    constexpr char kItemTypeKey[] = "item_type";
    constexpr char kRequiredTagsKey[] = "requiredtags";
    constexpr char kExcludedTagsKey[] = "excludedtags";
    constexpr char kMatchAllTagsKey[] = "match_all_tags";
    constexpr char kSearchTextKey[] = "search_text";

} // namespace

SteamQueryOptions parseQueryOptions(const QVariantMap& raw)
{
    SteamQueryOptions options;
    options.page = raw.value(kPageKey, kFirstPage).toInt();
    options.pageSize = std::max(0, raw.value(kPageSizeKey, kDefaultPageSize).toInt());
    options.queryType = raw.value(kQueryTypeKey, kDefaultQueryType).toUInt();
    options.itemType = raw.value(kItemTypeKey, kDefaultItemType).toUInt();
    options.filter.requiredTags = raw.value(kRequiredTagsKey).toStringList();
    options.filter.excludedTags = raw.value(kExcludedTagsKey).toStringList();
    options.filter.searchText = raw.value(kSearchTextKey).toString();
    options.filter.matchAnyTag = !raw.value(kMatchAllTagsKey).toBool();
    if (options.filter.requiredTags.size() > kTagCountForcingAnyMatch) {
        options.filter.matchAnyTag = true;
    }
    return options;
}

} // namespace lwpe_gui::steam
