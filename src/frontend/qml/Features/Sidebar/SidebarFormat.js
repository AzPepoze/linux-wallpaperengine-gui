.pragma library

function dateOnly(milliseconds) {
    const date = new Date(milliseconds)
    return Qt.formatDate(date, Qt.locale())
}

function dateTime(milliseconds) {
    const date = new Date(milliseconds)
    return Qt.formatDate(date, Qt.locale()) + " " + Qt.formatTime(date, Qt.locale())
}

function timestampMs(seconds) {
    return seconds ? seconds * 1000 : 0
}

function capitalize(text) {
    return text ? text.charAt(0).toUpperCase() + text.slice(1) : ""
}
