.pragma library

const KILO = 1024
const UNITS = ["B", "KB", "MB", "GB", "TB"]

function localeNumber(value) {
    return Number(value || 0).toLocaleString()
}

function bytes(value) {
    if (!value)
        return "Unknown"
    const index = Math.floor(Math.log(value) / Math.log(KILO))
    return parseFloat((value / Math.pow(KILO, index)).toFixed(2)) + " " + UNITS[index]
}
