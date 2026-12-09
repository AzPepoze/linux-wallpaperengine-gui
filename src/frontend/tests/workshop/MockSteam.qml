import QtQuick

QtObject {
    id: root

    // ============================
    // Config
    // ============================
    property bool available: true
    property string reason: "Steam is not running on this computer"
    property bool synchronous: true

    // ============================
    // State
    // ============================
    property var calls: []
    property var answers: ({
        isRunning: () => ({ result: root.available, error: "" }),
        query: () => ({ result: { items: [], total: 0 }, error: "" }),
        subscribe: () => ({ result: true, error: "" }),
        unsubscribe: () => ({ result: true, error: "" }),
        subscribedItems: () => ({ result: [], error: "" }),
        downloadingItems: () => ({ result: [], error: "" }),
        installInfo: () => ({ result: null, error: "" })
    })
    property var queued: []
    property int nextId: 1

    signal requestFinished(int requestId, var result, string error)
    signal availabilityChanged()

    // ============================
    // Helpers
    // ============================
    onAvailableChanged: root.availabilityChanged()

    function answer(method, args) {
        const handler = root.answers[method]
        return handler === undefined ? { result: undefined, error: "" } : handler(args)
    }

    function complete(method, args) {
        const requestId = root.nextId
        root.nextId += 1
        root.calls = root.calls.concat([{ method: method, args: args }])
        const outcome = root.answer(method, args)
        if (root.synchronous)
            root.requestFinished(requestId, outcome.result, outcome.error)
        else
            root.queued = root.queued.concat([{ requestId: requestId, outcome: outcome }])
        return requestId
    }

    function flush() {
        const pending = root.queued
        root.queued = []
        pending.forEach(item => root.requestFinished(item.requestId, item.outcome.result, item.outcome.error))
    }

    function callsFor(method) {
        return root.calls.filter(call => call.method === method)
    }

    // ============================
    // Main logic
    // ============================
    function isRunning() { return root.complete("isRunning", []) }
    function query(options) { return root.complete("query", [options]) }
    function subscribe(fileId) { return root.complete("subscribe", [fileId]) }
    function unsubscribe(fileId) { return root.complete("unsubscribe", [fileId]) }
    function subscribedItems() { return root.complete("subscribedItems", []) }
    function downloadingItems() { return root.complete("downloadingItems", []) }
    function installInfo(fileId) { return root.complete("installInfo", [fileId]) }
}
