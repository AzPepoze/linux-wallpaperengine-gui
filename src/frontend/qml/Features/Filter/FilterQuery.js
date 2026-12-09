.pragma library

// ============================
// Config
// ============================

// Same order as getSearchParameters() in src/frontend-old/svelte/features/workshop/scripts/workshopSearch.ts.
var SEARCH_KEYS = ["tags", "typetags", "ratingtags", "resolutiontags", "categorytags", "sourcetags", "utilitytags"]
var EXCLUDED_KEYS = ["ratingtags", "typetags"]

// ============================
// Helpers
// ============================

function activeNames(tags) {
    return Object.keys(tags).filter(name => tags[name])
}

function inactiveNames(tags, allNames) {
    return allNames.filter(name => !tags[name])
}

// ============================
// Main logic
// ============================

function categoryItems(category) {
    const groupItems = (category.groups || []).reduce((all, group) => all.concat(group.items), [])
    return category.items.concat(groupItems)
}

function searchParameters(filters, categories) {
    const result = { required: [], excluded: [] }
    for (const key of SEARCH_KEYS) {
        const category = categories.find(entry => entry.internalKey === key)
        const allNames = category ? categoryItems(category) : []
        if (allNames.length === 0)
            continue
        const tags = filters[key] || {}
        const active = activeNames(tags)
        if (active.length === allNames.length)
            continue
        if (EXCLUDED_KEYS.indexOf(key) !== -1)
            result.excluded = result.excluded.concat(inactiveNames(tags, allNames))
        else
            result.required = result.required.concat(active)
    }
    return result
}
