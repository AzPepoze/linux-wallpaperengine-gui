.pragma library

// ============================
// Config
// ============================

var executableName = "linux-wallpaperengine"
var commonOptionsUrl = "https://github.com/Almamu/linux-wallpaperengine?tab=readme-ov-file#-common-options"
var saveDelayMs = 300
var typingSaveDelayMs = 1000
// Keep in step with kScrollSpeedMin/Max in src/core/settings_store.h.
var scrollSpeedRange = { min: 0.5, max: 2 }
var contentMaxWidth = 850
var contentPaddingX = 60
var contentPaddingTop = 80
var contentPaddingBottom = 120
var sectionScrollMarginTop = 40
var sidebarWidth = 260
var emptyDetectedPaths = { wallpaperPath: "", assetsPath: "", workshopValid: false, assetsValid: false, engineImplementation: "", enginePath: "" }
var pageMargin = 20
var mobileBreakpoint = 900

// Config file keys (the names the backend stores). Keys whose Svelte name differs keep the config name.
// Engine options are not keys here: they live in engineOptions, see EngineOptions.js.
var keys = {
    customArgs: "customArgs",
    customArgsEnabled: "customArgsEnabled",
    noFullscreenPause: "noFullscreenPause",
    engineOptions: "engineOptions",
    binaryLocation: "customExecutableLocation",
    screenshot: "screenshot",
    screenshotDelay: "screenshotDelay",
    wallpaperEngineDir: "wallpaperEngineDir",
    workshopDir: "workshopDir",
    properties: "properties",
    wallpaperProperties: "wallpaperProperties",
    dumpStructure: "dumpStructure",
    playlist: "playlist",
    playlistInterval: "playlistInterval",
    nativeWayland: "nativeWayland",
    autostart: "autostart",
    dynamicUiTheme: "dynamicUiTheme",
    dynamicSidebarTheme: "dynamicSidebarTheme",
    transparentUi: "transparentUi",
    uiTransparency: "uiTransparency",
    steamPaths: "steamPaths",
    extraWallpaperDirs: "extraWallpaperDirs",
    enableScrollMask: "enableScrollMask",
    scrollSpeed: "scrollSpeed",
    hookEnabled: "hookEnabled",
    hideTrayLabel: "hideTrayLabel",
    language: "language",
    wallpaperChangeCommand: "wallpaperChangeCommand",
    enableGridWarpAnimation: "enableGridWarpAnimation",
    performanceMode: "performanceMode",
    doubleClickApply: "doubleClickApply"
}

// Defaults the Svelte loader applied when the config had no value.
var defaults = {
    playlist: "",
    playlistInterval: 0,
    enableGridWarpAnimation: true,
    performanceMode: false,
    doubleClickApply: false,
    language: "en",
    uiTransparency: 80,
    scrollSpeed: 1
}

// Native names of the shipped languages (same as the Svelte picker).
var languageOptions = [
    { value: "en", label: "English" },
    { value: "ru", label: "Русский" },
    { value: "th", label: "ไทย" },
    { value: "zh", label: "中文" },
    { value: "es", label: "Español" }
]

// ============================
// Helpers
// ============================

function localize(options, tr) {
    return options.map(function (option) {
        return { value: option.value, label: option.labelKey ? tr(option.labelKey) : option.label }
    })
}
