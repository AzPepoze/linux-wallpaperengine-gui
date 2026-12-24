pragma Singleton

import QtQuick

QtObject {
    id: manager

    // ============================
    // Config
    // ============================
    readonly property int defaultDurationMs: 3000
    readonly property int tickMs: 100

    signal closeRequested(int toastId)

    // ============================
    // State
    // ============================
    readonly property ListModel model: ListModel {}
    property int _nextId: 1

    // ============================
    // Helpers
    // ============================
    function indexOfToast(toastId) {
        for (let i = 0; i < manager.model.count; ++i) {
            if (manager.model.get(i).toastId === toastId)
                return i
        }
        return -1
    }

    // ============================
    // Main logic
    // ============================
    function show(message, type = "success", durationMs = manager.defaultDurationMs) {
        const toastId = manager._nextId++
        manager.model.insert(0, {
            toastId: toastId,
            message: message,
            type: type,
            duration: durationMs,
            remaining: durationMs,
            paused: false,
            closing: false
        })
        return toastId
    }

    function remove(toastId) {
        const index = manager.indexOfToast(toastId)
        if (index < 0 || manager.model.get(index).closing)
            return
        manager.model.setProperty(index, "closing", true)
        manager.closeRequested(toastId)
    }

    function finish(toastId) {
        const index = manager.indexOfToast(toastId)
        if (index >= 0)
            manager.model.remove(index)
    }

    function setPaused(toastId, paused) {
        const index = manager.indexOfToast(toastId)
        if (index >= 0)
            manager.model.setProperty(index, "paused", paused)
    }

    function clear() {
        manager.model.clear()
    }

    function tick(elapsedMs) {
        for (let i = manager.model.count - 1; i >= 0; --i) {
            const entry = manager.model.get(i)
            if (entry.paused || entry.closing)
                continue
            const remaining = entry.remaining - elapsedMs
            if (remaining <= 0) {
                manager.model.setProperty(i, "remaining", 0)
                manager.remove(entry.toastId)
            } else {
                manager.model.setProperty(i, "remaining", remaining)
            }
        }
    }

    readonly property Timer _timer: Timer {
        interval: manager.tickMs
        repeat: true
        running: manager.model.count > 0
        onTriggered: manager.tick(manager.tickMs)
    }
}
