import QtQuick

QtObject {
    id: root

    // ============================
    // Config
    // ============================
    required property var steam

    // ============================
    // State
    // ============================
    property var _waiting: ({})
    property var _early: ({})

    // ============================
    // Helpers
    // ============================
    function deliver(requestId, result, error) {
        const done = root._waiting[requestId]
        if (done === undefined) {
            root._early[requestId] = { result: result, error: error }
            return
        }
        delete root._waiting[requestId]
        done(result, error)
    }

    // ============================
    // Main logic
    // ============================
    readonly property Connections _link: Connections {
        target: root.steam

        function onRequestFinished(requestId, result, error) {
            root.deliver(requestId, result, error)
        }
    }

    // The steam service can answer before its request id is returned, so early answers are kept.
    function call(method, args, done) {
        const requestId = root.steam[method].apply(root.steam, args)
        const early = root._early[requestId]
        if (early !== undefined) {
            delete root._early[requestId]
            done(early.result, early.error)
            return
        }
        root._waiting[requestId] = done
    }

    function batch(calls, done) {
        const results = new Array(calls.length)
        let remaining = calls.length
        if (remaining === 0) {
            done(results)
            return
        }
        calls.forEach((request, index) => {
            root.call(request.method, request.args, (result, error) => {
                results[index] = { result: result, error: error }
                remaining -= 1
                if (remaining === 0)
                    done(results)
            })
        })
    }
}
