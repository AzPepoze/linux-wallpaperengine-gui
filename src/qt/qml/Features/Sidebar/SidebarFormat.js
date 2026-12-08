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
