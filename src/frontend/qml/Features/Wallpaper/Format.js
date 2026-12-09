.pragma library

const KILO = 1024
const UNITS = ["B", "KB", "MB", "GB", "TB"]

function localeNumber(value) {
    return Qt.locale().toString(Number(value || 0), "f", 0)
}

function bytes(value) {
    if (!value)
        return "Unknown"
    const index = Math.floor(Math.log(value) / Math.log(KILO))
    return parseFloat((value / Math.pow(KILO, index)).toFixed(2)) + " " + UNITS[index]
}
