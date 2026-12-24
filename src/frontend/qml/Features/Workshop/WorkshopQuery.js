.pragma library

// ============================
// Config
// ============================

var INFINITE_PAGE_SIZE = 50
var STEAM_OFFLINE_ERRORS = ["Steamworks client not initialized", "network connection to steam"]

// ============================
// Main logic
// ============================

function queryParams(options) {
    const params = {
        search_text: options.searchText,
        page: options.page,
        query_type: parseInt(options.sortOrder),
        item_type: parseInt(options.itemType),
        numperpage: options.infiniteScroll ? INFINITE_PAGE_SIZE : parseInt(options.pageSize)
    }
    if (options.requiredTags.length > 0)
        params.requiredtags = options.requiredTags
    if (options.excludedTags.length > 0)
        params.excludedtags = options.excludedTags
    return params
}

function isSteamOfflineError(message) {
    const text = message || ""
    return STEAM_OFFLINE_ERRORS.some(marker => text.indexOf(marker) !== -1)
}
