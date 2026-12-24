pragma Singleton

import QtQuick

// Values from the old Electron app's app.scss (:root).
// Dynamic tokens (set by core/theme.ts at runtime) can be replaced with applyOverrides().
//
// CSS custom property        Theme property            Overridable
// --text-color               textColor                 yes
// --text-inverse             textInverse               yes
// --text-muted               textMuted                 yes
// --bg-app                   bgApp                     yes
// --bg-modal                 bgModal                   yes
// --bg-overlay               bgOverlay                 yes
// --bg-surface               bgSurface                 yes
// --bg-surface-hover         bgSurfaceHover            yes
// --bg-surface-active        bgSurfaceActive           yes
// --btn-primary-bg           btnPrimaryBg              yes
// --btn-primary-hover-bg     btnPrimaryHoverBg         yes
// --btn-secondary-bg         btnSecondaryBg            yes
// --btn-secondary-hover-bg   btnSecondaryHoverBg       yes
// --border-color             borderColor               yes
// --border-color-hover       borderColorHover          yes
// --primary-raw-rgb          primaryRawRgb             yes (a color, not "r, g, b")
// --font-main                fontFamily
// --radius-sm .. --radius-full   radiusSm .. radiusFull
// --shadow-sm / -md / -lg    shadowSm / shadowMd / shadowLg   (offsetY, blur, color)
// --transition-base / -slow  durationBase / durationSlow / durationBackdrop (ms) and bezierCurve
//
// applyOverrides() takes the CSS names as keys and QML colors as values.
// Derived tokens (rangeFill, focusRing, ...) follow their source automatically.

QtObject {
    id: theme

    // ============================
    // Config
    // ============================
    readonly property string fontFamily: "Inter"
    readonly property string fontFamilyMono: "monospace"
    readonly property list<FontLoader> interFonts: [
        FontLoader { source: "fonts/Inter-Regular.ttf" },
        FontLoader { source: "fonts/Inter-Medium.ttf" },
        FontLoader { source: "fonts/Inter-SemiBold.ttf" },
        FontLoader { source: "fonts/Inter-Bold.ttf" }
    ]
    readonly property int fontSizeBase: 14
    readonly property int pillPaddingX: 12

    readonly property var bezierCurve: [0.4, 0, 0.2, 1, 1, 1]
    readonly property var springCurve: [0.34, 1.56, 0.64, 1, 1, 1]
    readonly property var easeOutCurve: [0, 0, 0.58, 1, 1, 1]

    readonly property int radiusSm: 8
    readonly property int radiusMd: 10
    readonly property int radiusLg: 12
    readonly property int radiusXl: 16
    readonly property int radiusFull: 9999

    readonly property int toolbarControlHeight: 36
    readonly property int toolbarGap: 8
    readonly property int toolbarRowGap: 8
    readonly property int pageMargin: 20
    readonly property int spinnerSize: 40
    readonly property int spinnerThickness: 4

    readonly property QtObject shadowSm: QtObject {
        readonly property real offsetY: 2
        readonly property real blur: 6
        readonly property color color: Qt.rgba(0, 0, 0, 0.3)
    }
    readonly property QtObject shadowMd: QtObject {
        readonly property real offsetY: 4
        readonly property real blur: 12
        readonly property color color: Qt.rgba(0, 0, 0, 0.4)
    }
    readonly property QtObject shadowLg: QtObject {
        readonly property real offsetY: 10
        readonly property real blur: 25
        readonly property color color: Qt.rgba(0, 0, 0, 0.5)
    }

    readonly property var _defaults: ({
        "--text-color": Qt.rgba(1, 1, 1, 0.87),
        "--text-inverse": Qt.rgba(0, 0, 0, 0.87),
        "--text-muted": Qt.rgba(1, 1, 1, 0.4),
        "--bg-app": Qt.rgba(29 / 255, 29 / 255, 29 / 255, 1),
        "--bg-modal": Qt.rgba(20 / 255, 20 / 255, 20 / 255, 0.5),
        "--bg-overlay": Qt.rgba(45 / 255, 45 / 255, 45 / 255, 0.8),
        "--bg-surface": Qt.rgba(61 / 255, 61 / 255, 61 / 255, 0.4),
        "--bg-surface-hover": Qt.rgba(1, 1, 1, 0.15),
        "--bg-surface-active": Qt.rgba(1, 1, 1, 0.08),
        "--btn-primary-bg": "#007bff",
        "--btn-primary-hover-bg": "#53a6ff",
        "--btn-secondary-bg": "#2a2a2a",
        "--btn-secondary-hover-bg": "#464646",
        "--border-color": Qt.rgba(1, 1, 1, 0.08),
        "--border-color-hover": Qt.rgba(1, 1, 1, 0.15),
        "--primary-raw-rgb": "#007bff"
    })

    readonly property var overrideNames: ({
        "--text-color": "textColor",
        "--text-inverse": "textInverse",
        "--text-muted": "textMuted",
        "--bg-app": "bgApp",
        "--bg-modal": "bgModal",
        "--bg-overlay": "bgOverlay",
        "--bg-surface": "bgSurface",
        "--bg-surface-hover": "bgSurfaceHover",
        "--bg-surface-active": "bgSurfaceActive",
        "--btn-primary-bg": "btnPrimaryBg",
        "--btn-primary-hover-bg": "btnPrimaryHoverBg",
        "--btn-secondary-bg": "btnSecondaryBg",
        "--btn-secondary-hover-bg": "btnSecondaryHoverBg",
        "--border-color": "borderColor",
        "--border-color-hover": "borderColorHover",
        "--primary-raw-rgb": "primaryRawRgb"
    })

    // ============================
    // State
    // ============================
    property bool performanceMode: false
    property real scrollSpeed: 1
    // Distance of one mouse-wheel notch at scroll speed 1; Qt reports a notch as 120 angle units.
    readonly property real wheelNotchPx: 120
    readonly property real wheelNotchAngle: 120
    readonly property real wheelScale: scrollSpeed * wheelNotchPx / wheelNotchAngle
    property var _warnedTokens: ({})

    // Base text and background
    property color textColor: _defaults["--text-color"]
    property color textInverse: _defaults["--text-inverse"]
    property color textMuted: _defaults["--text-muted"]
    property color bgApp: _defaults["--bg-app"]

    // Surfaces and overlays
    property color bgSurface: _defaults["--bg-surface"]
    property color bgSurfaceHover: _defaults["--bg-surface-hover"]
    property color bgSurfaceActive: _defaults["--bg-surface-active"]
    property color bgOverlay: _defaults["--bg-overlay"]
    property color bgModal: _defaults["--bg-modal"]
    readonly property color topBarBg: Qt.rgba(0, 0, 0, 0.3)

    // Brand
    property color primaryRawRgb: _defaults["--primary-raw-rgb"]
    property color btnPrimaryBg: _defaults["--btn-primary-bg"]
    property color btnPrimaryHoverBg: _defaults["--btn-primary-hover-bg"]
    readonly property color colorWhite: "#ffffff"
    readonly property color colorBlack: "#000000"
    readonly property color btnPrimaryText: colorWhite
    property color btnSecondaryBg: _defaults["--btn-secondary-bg"]
    property color btnSecondaryHoverBg: _defaults["--btn-secondary-hover-bg"]
    readonly property color shadowPrimary: Qt.alpha(primaryRawRgb, 0.3)
    readonly property color shadowPrimaryGlow: Qt.alpha(primaryRawRgb, 0.7)

    // Status
    readonly property color successBg: "#28a745"
    readonly property color successBorder: "#1e7e34"
    readonly property color successColor: "#ffffff"
    readonly property color errorBg: "#dc3545"
    readonly property color errorBorder: "#bd2130"
    readonly property color errorColor: "#ff3131"
    readonly property color errorBgTranslucent: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.1)
    readonly property color downloadProgress: "#ffd700"
    readonly property color warnBg: "#ffc107"
    readonly property color warnBorder: "#d39e00"
    readonly property color warnColor: "#000000"
    readonly property color infoBg: "#17a2b8"
    readonly property color infoBorder: "#117a8b"
    readonly property color infoColor: "#ffffff"
    readonly property color playlistHighlight: Qt.rgba(181 / 255, 102 / 255, 1, 0.4)
    readonly property color playlistHighlightBorder: Qt.rgba(181 / 255, 102 / 255, 1, 0.8)

    // Stats
    readonly property color statType: "#7dd3fc"
    readonly property color statTag: "#fbbf24"
    readonly property color statFolder: "#86efac"
    readonly property color statViews: "#60a5fa"
    readonly property color statSubs: "#a78bfa"
    readonly property color statDate: "#94a3b8"

    // Translucent and focus
    readonly property color itemBgTranslucent: Qt.rgba(66 / 255, 66 / 255, 66 / 255, 0.5)
    readonly property color bgPrimaryTranslucent: Qt.alpha(primaryRawRgb, 0.1)
    readonly property color focusRing: Qt.alpha(primaryRawRgb, 0.25)
    readonly property color focusRingLight: Qt.alpha(primaryRawRgb, 0.15)
    readonly property color badgeBg: Qt.rgba(0, 0, 0, 0.6)
    readonly property color previewPlaceholderBg: "#3a3a3a"

    // Borders
    property color borderColor: _defaults["--border-color"]
    property color borderColorHover: _defaults["--border-color-hover"]

    // Extra tints used by the Svelte components (white at low alpha)
    readonly property color tintFaint: Qt.rgba(1, 1, 1, 0.04)
    readonly property color tintSoft: Qt.rgba(1, 1, 1, 0.08)
    readonly property color tintMedium: Qt.rgba(1, 1, 1, 0.1)
    readonly property color tintStrong: Qt.rgba(1, 1, 1, 0.15)
    readonly property color tintStrongest: Qt.rgba(1, 1, 1, 0.2)
    readonly property color collapseAccent: "#92deff"
    readonly property color collapseAccentLight: "#b4e8ff"

    // Derived (follow their sources)
    readonly property color rangeFill: mix(btnPrimaryBg, colorWhite, 0.3)
    readonly property color link: mix(btnPrimaryBg, colorWhite, 0.3)
    readonly property color rangeTrack: Qt.alpha(textColor, 0.18 * textColor.a)

    // ============================
    // Helpers
    // ============================
    function duration(ms) {
        return performanceMode ? 0 : ms
    }

    function mix(base, other, otherWeight) {
        const w = otherWeight
        const o = Qt.color(other)
        return Qt.rgba(
            base.r * (1 - w) + o.r * w,
            base.g * (1 - w) + o.g * w,
            base.b * (1 - w) + o.b * w,
            base.a
        )
    }

    readonly property int durationBase: duration(200)
    readonly property int durationSlow: duration(300)
    // Electron view switch (WallpaperItemGrid/List.svelte): fly x -/+20, in delay 200ms + duration 200ms, out duration 200ms.
    readonly property int durationViewSwitch: duration(200)
    readonly property int delayViewSwitchEnter: duration(200)
    readonly property int viewSwitchFlyOffset: 20
    // Old app: html { transition: background-color 0.8s ease } (app.scss).
    readonly property int durationBackdrop: duration(800)
    readonly property int durationSpinner: duration(1000)
    readonly property int durationShimmer: duration(1400)

    function isColorValue(value) {
        return typeof value === "object" && value !== null && value.a !== undefined
    }

    function warnNonColor(cssName) {
        if (_warnedTokens[cssName])
            return
        _warnedTokens[cssName] = true
        console.warn("Theme.applyOverrides: ignored non-color value for " + cssName)
    }

    // Overrides for dynamic tokens. Keys are CSS names, values are colors.
    function applyOverrides(map) {
        for (const cssName in map) {
            const propName = overrideNames[cssName]
            if (!propName)
                continue
            const value = map[cssName]
            if (isColorValue(value))
                theme[propName] = value
            else
                warnNonColor(cssName)
        }
    }

    function resetOverrides() {
        for (const cssName in overrideNames)
            theme[overrideNames[cssName]] = _defaults[cssName]
    }
}
