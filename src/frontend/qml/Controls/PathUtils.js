.pragma library

function toLocalPath(url) {
    const text = url.toString()
    const prefix = "file://"
    if (text.indexOf(prefix) !== 0)
        return text
    return decodeURIComponent(text.slice(prefix.length))
}
