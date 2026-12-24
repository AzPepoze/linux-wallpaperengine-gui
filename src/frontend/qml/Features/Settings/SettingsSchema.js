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
var keys = {
    fps: "FPS",
    silence: "SILENCE",
    customArgs: "customArgs",
    customArgsEnabled: "customArgsEnabled",
    volume: "volume",
    noAutomute: "noAutomute",
    noAudioProcessing: "noAudioProcessing",
    scaling: "scaling",
    clamping: "clamping",
    layer: "layer",
    transition: "transition",
    transitionDuration: "transitionDuration",
    transitionMode: "transitionMode",
    disableMouse: "disableMouse",
    disableParallax: "disableParallax",
    noFullscreenPause: "noFullscreenPause",
    disableParticles: "disableParticles",
    binaryLocation: "customExecutableLocation",
    fullscreenPauseOnlyActive: "fullscreenPauseOnlyActive",
    fullscreenPauseIgnoreAppIds: "fullscreenPauseIgnoreAppIds",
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
    layer: "bottom",
    transition: "",
    transitionDuration: 0,
    transitionMode: "",
    fullscreenPauseIgnoreAppIds: [],
    playlist: "",
    playlistInterval: 0,
    enableGridWarpAnimation: true,
    performanceMode: false,
    doubleClickApply: false,
    language: "en",
    uiTransparency: 80,
    scrollSpeed: 1,
    volume: 100
}

var scalingOptions = [
    { value: "default", labelKey: "settings.generalScaling.default" },
    { value: "stretch", labelKey: "settings.generalScaling.stretch" },
    { value: "fit", labelKey: "settings.generalScaling.fit" },
    { value: "fill", labelKey: "settings.generalScaling.fill" }
]

var clampingOptions = [
    { value: "clamp", labelKey: "settings.generalClamping.clamp" },
    { value: "border", labelKey: "settings.generalClamping.border" },
    { value: "repeat", labelKey: "settings.generalClamping.repeat" }
]

var layerOptions = [
    { value: "bottom", labelKey: "settings.generalLayer.bottom" },
    { value: "background", labelKey: "settings.generalLayer.background" },
    { value: "top", labelKey: "settings.generalLayer.top" },
    { value: "overlay", labelKey: "settings.generalLayer.overlay" }
]

// Engine effect names are proper nouns and are not translated.
var effectOptions = [
    { value: "fade", label: "Fade" },
    { value: "mosaic", label: "Mosaic" },
    { value: "diffuse", label: "Diffuse" },
    { value: "horizontal_slide", label: "Horizontal Slide" },
    { value: "vertical_slide", label: "Vertical Slide" },
    { value: "horizontal_fade", label: "Horizontal Fade" },
    { value: "vertical_fade", label: "Vertical Fade" },
    { value: "clouds", label: "Clouds" },
    { value: "burnt_paper", label: "Burnt Paper" },
    { value: "circular", label: "Circular" },
    { value: "zipper", label: "Zipper" },
    { value: "door", label: "Door" },
    { value: "lines", label: "Lines" },
    { value: "zoom", label: "Zoom" },
    { value: "drip", label: "Drip" },
    { value: "pixelate", label: "Pixelate" },
    { value: "bricks", label: "Bricks" },
    { value: "paint", label: "Paint" },
    { value: "fade_to_black", label: "Fade to Black" },
    { value: "twister", label: "Twister" },
    { value: "black_hole", label: "Black Hole" },
    { value: "crt", label: "CRT" },
    { value: "radial_wipe", label: "Radial Wipe" },
    { value: "glass_shatter", label: "Glass Shatter" },
    { value: "bullets", label: "Bullets" },
    { value: "ice", label: "Ice" },
    { value: "boilover", label: "Boilover" }
]

var transitionOptions = [
    { value: "", labelKey: "settings.general.transitionEffectDefault" },
    { value: "none", labelKey: "settings.general.transitionEffectNone" },
    { value: "random", labelKey: "settings.general.transitionEffectRandom" }
].concat(effectOptions)

var transitionModeOptions = [
    { value: "", labelKey: "settings.general.transitionModeDefault" },
    { value: "freeze", labelKey: "settings.general.transitionModeFreeze" },
    { value: "continue", labelKey: "settings.general.transitionModeContinue" }
]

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
