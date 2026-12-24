import QtQuick
import LwpeGui.App

QtObject {
    id: root

    // ============================
    // Config
    // ============================
    required property var steam
    required property var calls
    property int pollIntervalMs: 1000
    property int maxMissingTicks: 60

    // ============================
    // State
    // ============================
    property var progress: ({})
    property var downloaded: ({})
    property var subscribed: ({})
    property var missingTicks: ({})
    property bool polling: false
    readonly property bool active: Object.keys(root.progress).length > 0

    // ============================
    // Helpers
    // ============================
    function withEntry(map, key, value) {
        const next = Object.assign({}, map)
        next[key] = value
        return next
    }

    function withoutEntry(map, key) {
        const next = Object.assign({}, map)
        delete next[key]
        return next
    }

    function uniqueIds(ids) {
        return ids.filter((id, index) => ids.indexOf(id) === index)
    }

    function percentOf(entry) {
        if (!entry || !(entry.total > 0))
            return 0
        return Math.round(Number(entry.current) / Number(entry.total) * 100)
    }

    function stateFor(fileId) {
        const isSubscribed = root.subscribed[fileId] === true
        const isDownloaded = root.downloaded[fileId] === true
        const entry = root.progress[fileId]
        return {
            isSubscribed: isSubscribed,
            isDownloaded: isDownloaded,
            isDownloading: entry !== undefined || (isSubscribed && !isDownloaded),
            percent: root.percentOf(entry)
        }
    }

    function failed(results) {
        const error = results.find(result => result.error)
        if (error === undefined)
            return false
        console.warn("Workshop download poll failed: " + error.error)
        return true
    }

    // ============================
    // Main logic
    // ============================
    readonly property Timer pollTimer: Timer {
        interval: root.pollIntervalMs
        repeat: true
        running: root.active
        onTriggered: root.poll()
    }

    function poll() {
        if (root.polling)
            return
        root.polling = true
        root.calls.batch([
            { method: "isRunning", args: [] },
            { method: "subscribedItems", args: [] },
            { method: "downloadingItems", args: [] }
        ], root.onSnapshot)
    }

    function onSnapshot(results) {
        if (root.failed(results)) {
            root.polling = false
            return
        }
        if (results[0].result !== true) {
            root.progress = {}
            root.polling = false
            return
        }
        const subscribedIds = results[1].result || []
        const downloading = results[2].result || []
        const ids = root.uniqueIds(subscribedIds
            .concat(downloading.map(item => item.fileId))
            .concat(Object.keys(root.progress)))
        root.calls.batch(ids.map(id => ({ method: "installInfo", args: [id] })),
                         installs => root.onInstalls(ids, subscribedIds, downloading, installs))
    }

    function onInstalls(ids, subscribedIds, downloading, installs) {
        if (root.failed(installs)) {
            root.polling = false
            return
        }
        const installed = {}
        ids.forEach((id, index) => { installed[id] = !!installs[index].result })

        const progress = Object.assign({}, root.progress)
        const downloaded = Object.assign({}, root.downloaded)
        const missing = Object.assign({}, root.missingTicks)
        const subscribed = {}
        subscribedIds.forEach(id => { subscribed[id] = true })

        subscribedIds.forEach(id => {
            if (installed[id])
                downloaded[id] = true
            else if (progress[id] === undefined)
                progress[id] = { current: 0, total: 0 }
        })

        const reported = {}
        downloading.forEach(item => {
            reported[item.fileId] = true
            missing[item.fileId] = 0
            progress[item.fileId] = { current: parseInt(item.current), total: parseInt(item.total) }
        })

        Object.keys(progress).forEach(id => {
            if (installed[id]) {
                downloaded[id] = true
                delete progress[id]
                delete missing[id]
                return
            }
            if (reported[id])
                return
            missing[id] = (missing[id] || 0) + 1
            if (missing[id] >= root.maxMissingTicks) {
                delete progress[id]
                delete missing[id]
            }
        })

        root.progress = progress
        root.downloaded = downloaded
        root.subscribed = subscribed
        root.missingTicks = missing
        root.polling = false
    }

    function subscribe(fileId) {
        if (root.progress[fileId] !== undefined)
            return
        root.progress = root.withEntry(root.progress, fileId, { current: 0, total: 0 })
        root.downloaded = root.withEntry(root.downloaded, fileId, false)
        root.calls.call("subscribe", [fileId], (result, error) => {
            if (!error)
                return
            console.warn("Workshop subscribe failed for " + fileId + ": " + error)
            root.progress = root.withoutEntry(root.progress, fileId)
            root.downloaded = root.withEntry(root.downloaded, fileId, false)
        })
    }

    function unsubscribe(fileId) {
        root.calls.call("unsubscribe", [fileId], (result, error) => {
            if (error) {
                console.warn("Workshop unsubscribe failed for " + fileId + ": " + error)
                return
            }
            root.downloaded = root.withEntry(root.downloaded, fileId, false)
            root.subscribed = root.withoutEntry(root.subscribed, fileId)
            root.progress = root.withoutEntry(root.progress, fileId)
            FilterModel.removeSubscribedId(fileId)
        })
    }

    Component.onCompleted: root.poll()
}
