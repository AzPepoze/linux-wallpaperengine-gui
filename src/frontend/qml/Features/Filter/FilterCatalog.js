.pragma library

.import "../Wallpaper/Strings.js" as Strings

// ============================
// Config
// ============================

// Values from src/frontend-old/shared/filterConstants.ts (FILTER_CATEGORIES).
var CATEGORIES = [
    { name: "Type", internalKey: "typetags", items: ["Application", "Scene", "Video", "Web"] },
    {
        name: "Genre", internalKey: "tags",
        items: ["Abstract", "Animal", "Anime", "CGI", "Cartoon", "Cyberpunk", "Fantasy", "Game", "Girls", "Guys",
                "Landscape", "MMD", "Medieval", "Memes", "Music", "Nature", "Pixel art", "Relaxing", "Retro",
                "Sci-Fi", "Sports", "Technology", "Television", "Unspecified", "Vehicle"]
    },
    { name: "Age Rating", internalKey: "ratingtags", items: ["Everyone", "Questionable", "Mature"] },
    {
        name: "Resolution", internalKey: "resolutiontags",
        items: ["1280 x 720", "1366 x 768", "1920 x 1080", "2560 x 1440", "3840 x 2160",
                "Standard Definition", "Dynamic resolution", "Other resolution"],
        groups: [
            { name: "Ultrawide", items: ["Ultrawide 2560 x 1080", "Ultrawide 3440 x 1440", "Ultrawide Standard Definition"] },
            { name: "Dual Monitor", items: ["Dual 3840 x 1080", "Dual 5120 x 1440", "Dual 7680 x 2160", "Dual Standard Definition"] },
            { name: "Triple Monitor", items: ["Triple 11520 x 2160", "Triple 4096 x 768", "Triple 5760 x 1080", "Triple 7680 x 1440", "Triple Standard Definition"] },
            { name: "Portrait Monitor / Phone", items: ["Portrait 1080 x 1920", "Portrait 1440 x 2560", "Portrait 2160 x 3840", "Portrait 720 x 1280", "Portrait Standard Definition"] }
        ]
    },
    { name: "Category", internalKey: "categorytags", items: ["Preset", "Wallpaper"] },
    { name: "Source", internalKey: "sourcetags", items: ["Local", "Workshop"] },
    { name: "Miscellaneous", internalKey: "utilitytags", items: [] }
]

// Label namespace per category, as in ITEM_NS of FilterCategorySection.svelte.
var ITEM_NAMESPACES = {
    typetags: "filter.type",
    tags: "filter.genre",
    ratingtags: "filter.items",
    categorytags: "filter.items",
    sourcetags: "filter.items",
    resolutiontags: "filter.items"
}

var GROUP_NAMESPACE = "filter.items"

// ============================
// Helpers
// ============================

function translated(i18n, key, fallback) {
    const text = Strings.tr(i18n, key)
    return text === key ? fallback : text
}

// ============================
// Main logic
// ============================

function categoryTitle(i18n, category) {
    return translated(i18n, "filter.categories." + category.internalKey, category.name)
}

function itemLabel(i18n, categoryKey, item) {
    const namespace = ITEM_NAMESPACES[categoryKey]
    if (!namespace)
        return item
    return translated(i18n, namespace + "." + item, item)
}

function groupTitle(i18n, group) {
    return translated(i18n, "filter.groups." + group.name, group.name)
}

function groupItemLabel(i18n, item) {
    return translated(i18n, GROUP_NAMESPACE + "." + item, item)
}
