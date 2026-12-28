import QtQml
import "EngineOptions.js" as EngineOptions

// Gives the setting controls the same value/set/setTyped as SettingsState, for one engine option by any of its names.
QtObject {
    id: adapter

    // ============================
    // Config
    // ============================

    required property var base
    property var groups: []

    // ============================
    // Config keys
    // ============================

    readonly property string mapKey: "engineOptions"

    // ============================
    // Helpers
    // ============================

    function optionFor(name) {
        return EngineOptions.findOption(adapter.groups, name)
    }

    function storedMap() {
        return adapter.base.value(adapter.mapKey) || {}
    }

    // The stored value under any spelling of the option, or its default when unset.
    function value(name) {
        const option = adapter.optionFor(name)
        if (option === null)
            return undefined
        const stored = adapter.storedMap()
        for (let i = 0; i < option.names.length; i++) {
            const found = stored[option.names[i]]
            if (found !== undefined && found !== null)
                return found
        }
        return EngineOptions.defaultValue(option)
    }

    // The value as the engine reads it: null for unset, undefined when the input is not a valid value.
    function typedFor(option, next) {
        if (next === null || next === undefined)
            return null
        if (option.kind === "flag")
            return next === true
        if (option.kind === "repeat")
            return Array.isArray(next) ? next : null
        if (option.kind === "int" || option.kind === "real")
            return adapter.typedNumber(next)
        return next === "" ? null : String(next)
    }

    function typedNumber(next) {
        if (typeof next === "number")
            return isNaN(next) ? undefined : next
        const text = String(next).trim()
        if (text === "")
            return null
        const parsed = Number(text)
        return isNaN(parsed) ? undefined : parsed
    }

    // Writes the whole map: the other options stay as they are.
    function write(name, next, writeMap) {
        const option = adapter.optionFor(name)
        if (option === null)
            return
        const typed = adapter.typedFor(option, next)
        if (typed === undefined)
            return
        const map = Object.assign({}, adapter.storedMap())
        adapter.clearOtherSpellings(option, map)
        map[EngineOptions.longName(option)] = typed
        writeMap(adapter.mapKey, map)
    }

    // value() returns the first spelling that holds a value, so the other spellings must be unset.
    function clearOtherSpellings(option, map) {
        const own = EngineOptions.longName(option)
        for (let i = 0; i < option.names.length; i++) {
            const spelling = option.names[i]
            if (spelling !== own && map[spelling] !== undefined && map[spelling] !== null)
                map[spelling] = null
        }
    }

    // ============================
    // Main logic
    // ============================

    function set(name, next) {
        adapter.write(name, next, (key, map) => adapter.base.set(key, map))
    }

    function setTyped(name, next) {
        adapter.write(name, next, (key, map) => adapter.base.setTyped(key, map))
    }
}
