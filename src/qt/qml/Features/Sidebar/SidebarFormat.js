.pragma library

function dateOnly(milliseconds) {
    const date = new Date(milliseconds)
    return Qt.formatDate(date, Qt.locale().dateFormat(Locale.ShortFormat))
}

function dateTime(milliseconds) {
    const date = new Date(milliseconds)
    return Qt.formatDate(date, Qt.locale().dateFormat(Locale.ShortFormat)) + " " + Qt.formatTime(date, Qt.locale().timeFormat(Locale.ShortFormat))
}

function timestampMs(seconds) {
    return seconds ? seconds * 1000 : 0
}
