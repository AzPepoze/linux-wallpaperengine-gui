.pragma library

const ERROR_PATTERN = /\b(FATAL|ERROR|Failed|Error)\b/g
const WARNING_PATTERN = /\b(WARNING|WARN|Warning)\b/g
const SUCCESS_PATTERN = /\b(SUCCESS|OK|Success|Started|Connected)\b/g
const REGEX_SPECIAL = /[-\/\\^$*+?.()|[\]{}]/g
const ENTITY_SOURCE = "&#?[a-zA-Z0-9]+;"
// Same FNV-1a pastel rule as Logger::categoryColor in src/core/logger.cpp.
const FNV_OFFSET_BASIS = 2166136261
const FNV_PRIME = 16777619
const HUE_DEGREES = 360
const CATEGORY_SATURATION = 0.45
const CATEGORY_LIGHTNESS = 0.75
const BADGE_FILL_ALPHA = 0.25
const BADGE_TEXT_LIGHTNESS = 0.85

function escapeHtml(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

function cssColor(color) {
    const channel = (value) => Math.round(value * 255)
    return "rgba(" + channel(color.r) + "," + channel(color.g) + "," + channel(color.b) + "," + color.a + ")"
}

function statusSpan(color) {
    return '<span style="color:' + cssColor(color) + '; font-weight:bold">$&</span>'
}

function colorize(message, palette) {
    if (!message)
        return ""
    let html = escapeHtml(message)
    html = html.replace(ERROR_PATTERN, statusSpan(palette.error))
    html = html.replace(WARNING_PATTERN, statusSpan(palette.warning))
    html = html.replace(SUCCESS_PATTERN, statusSpan(palette.success))
    return html
}

function highlight(html, query, palette) {
    if (!query)
        return html
    const escaped = escapeHtml(query).replace(REGEX_SPECIAL, "\\$&")
    // Entities are consumed whole so a match never splits one; the query is escaped to match the html.
    const pattern = new RegExp("(" + escaped + ")(?![^<>]*>)|" + ENTITY_SOURCE, "gi")
    const style = "background-color:" + cssColor(palette.highlight) + "; color:" + cssColor(palette.highlightText)
    return html.replace(pattern, (match, hit) => hit === undefined ? match : '<span style="' + style + '">' + hit + '</span>')
}

function render(message, query, palette) {
    return highlight(colorize(message, palette), query, palette)
}

function fnv1a32(text) {
    let hash = FNV_OFFSET_BASIS >>> 0
    const bytes = unescape(encodeURIComponent(text || ""))
    for (let i = 0; i < bytes.length; ++i) {
        hash ^= bytes.charCodeAt(i)
        hash = Math.imul(hash, FNV_PRIME) >>> 0
    }
    return hash >>> 0
}

function categoryHue(category) {
    return (fnv1a32(category) % HUE_DEGREES) / HUE_DEGREES
}

function badgeFill(category) {
    return Qt.hsla(categoryHue(category), CATEGORY_SATURATION, CATEGORY_LIGHTNESS, BADGE_FILL_ALPHA)
}

function badgeTextColor(category) {
    return Qt.hsla(categoryHue(category), CATEGORY_SATURATION, BADGE_TEXT_LIGHTNESS, 1)
}
