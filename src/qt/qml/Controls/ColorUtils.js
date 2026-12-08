.pragma library

function hexToRgbFloat(hex) {
    const digits = hex.replace("#", "")
    const full = digits.length === 3 ? digits.split("").map(c => c + c).join("") : digits
    const r = parseInt(full.slice(0, 2), 16) / 255
    const g = parseInt(full.slice(2, 4), 16) / 255
    const b = parseInt(full.slice(4, 6), 16) / 255
    return [r, g, b].map(v => v.toFixed(3)).join(" ")
}

function rgbFloatToHex(value) {
    const parts = value.trim().split(/\s+/).map(Number)
    if (parts.length !== 3 || parts.some(isNaN))
        return "#000000"
    return "#" + parts.map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("")
}

function rgbFloatToQtColor(value) {
    const parts = value.trim().split(/\s+/).map(Number)
    return Qt.rgba(parts[0], parts[1], parts[2], 1)
}
