import QtQuick
import LwpeGui.Controls
import "SettingsSchema.js" as Schema

Item {
    visible: false
    id: state

    // ============================
    // Config
    // ============================

    required property var store

    // ============================
    // State
    // ============================

    property var values: ({})
    property bool loaded: false
    property var pending: ({})

    // ============================
    // Helpers
    // ============================

    function value(key) {
        const stored = state.values[key]
        return stored === undefined ? Schema.defaults[key] : stored
    }

    function put(key, next) {
        const copy = Object.assign({}, state.values)
        copy[key] = next
        state.values = copy
    }

    function stage(key, next, delay) {
        state.put(key, next)
        state.pending[key] = next
        state.store.preview(key, next)
        saveTimer.interval = delay
        saveTimer.restart()
    }

    function set(key, next) {
        state.stage(key, next, Schema.saveDelayMs)
    }

    function setTyped(key, next) {
        state.stage(key, next, Schema.typingSaveDelayMs)
    }

    function refresh() {
        const next = {}
        for (const key of Object.values(Schema.keys)) {
            next[key] = state.store.value(key)
        }
        for (const key in state.pending) {
            next[key] = state.pending[key]
        }
        state.values = next
    }

    function flush() {
        saveTimer.stop()
        if (Object.keys(state.pending).length === 0)
            return
        for (const key in state.pending) {
            state.store.setValue(key, state.pending[key])
        }
        state.pending = ({})
    }

    // ============================
    // Main logic
    // ============================

    Component.onCompleted: state.refresh()
    Component.onDestruction: state.flush()

    Connections {
        target: Qt.application

        function onAboutToQuit() {
            state.flush()
        }
    }

    Connections {
        target: state.store

        function onLoaded() {
            state.refresh()
            state.loaded = true
        }

        function onValueChanged(key, next) {
            if (!Object.prototype.hasOwnProperty.call(state.pending, key))
                state.put(key, next)
        }

        function onSaveFailed(key, reason) {
            ToastManager.show(Strings.t("settings.messages.saveFailed", { error: reason }), "error")
        }
    }

    Timer {
        id: saveTimer

        interval: Schema.saveDelayMs
        onTriggered: state.flush()
    }
}
