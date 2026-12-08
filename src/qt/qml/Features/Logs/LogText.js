.pragma library

const ERROR_PATTERN = /\b(FATAL|ERROR|Failed|Error)\b/g
const WARNING_PATTERN = /\b(WARNING|WARN|Warning)\b/g
const SUCCESS_PATTERN = /\b(SUCCESS|OK|Success|Started|Connected)\b/g
const REGEX_SPECIAL = /[-\/\\^$*+?.()|[\]{}]/g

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
    const escaped = query.replace(REGEX_SPECIAL, "\\$&")
    const pattern = new RegExp("(" + escaped + ")(?![^<>]*>)", "gi")
    const style = "background-color:" + cssColor(palette.highlight) + "; color:" + cssColor(palette.highlightText)
    return html.replace(pattern, '<span style="' + style + '">$1</span>')
}

function render(message, query, palette) {
    return highlight(colorize(message, palette), query, palette)
}
