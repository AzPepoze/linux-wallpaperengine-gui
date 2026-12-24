import QtQuick
import LwpeGui.Controls
import "WorkshopQuery.js" as Query

QtObject {
    id: root

    // ============================
    // Config
    // ============================
    required property var steam
    required property var calls
    required property var store
    required property var model
    required property var i18n
    property var tagsSource: null
    property var workshopFilters: null
    property var requiredTags: []
    property var excludedTags: []
    property int launchRecheckMs: 5000
    readonly property string steamUrl: "steam://open/main"

    // ============================
    // State
    // ============================
    property bool steamRunning: true
    property string searchError: ""
    property string searchText: ""
    property string sortOrder: "0"
    property string itemType: "13"
    property string pageSize: "50"
    property bool infiniteScroll: false
    property string viewMode: "grid"
    property bool searching: false
    property bool browseLoading: false
    property bool showFilterPanel: false
    property bool filtersLoaded: false
    property bool initialLoadDone: false
    property int requestSeq: 0
    property int pendingPage: 0
    property bool pendingIsSearch: false
    property int lastTotalItems: 0
    readonly property int itemsPerPage: parseInt(root.pageSize)
    readonly property int currentPage: root.model.page - 1
    readonly property int totalItems: root.model.totalItems
    readonly property bool hasMore: root.model.hasMore

    // ============================
    // Helpers
    // ============================
    function t(key, params) {
        void root.i18n.revision
        return root.i18n.t(key, params || {})
    }

    function toast(message, type) {
        ToastManager.show(message, type)
    }

    function maybeSearchInitial() {
        if (root.initialLoadDone || !root.filtersLoaded || !root.steamRunning)
            return
        root.initialLoadDone = true
        root.search()
    }

    // ============================
    // Main logic
    // ============================
    readonly property Connections _availability: Connections {
        target: root.steam

        function onAvailabilityChanged() {
            const wasRunning = root.steamRunning
            root.steamRunning = root.steam.available
            if (wasRunning || !root.steamRunning)
                return
            if (root.initialLoadDone)
                root.search()
            else
                root.maybeSearchInitial()
        }
    }

    readonly property Connections _filters: Connections {
        target: root.workshopFilters

        function onLoaded() {
            root.filtersLoaded = true
            root.maybeSearchInitial()
        }

        function onFiltersChanged() {
            // load() emits filtersChanged before loaded; initialLoadDone avoids a second search.
            if (root.initialLoadDone)
                root.search()
        }
    }

    readonly property Timer launchTimer: Timer {
        interval: root.launchRecheckMs
        onTriggered: root.retry()
    }

    onItemsPerPageChanged: root.model.itemsPerPage = root.itemsPerPage

    function refreshSteam(done) {
        root.calls.call("isRunning", [], (result, error) => {
            root.steamRunning = !error && result === true
            if (done)
                done()
        })
    }

    function retry() {
        root.refreshSteam(() => {
            if (root.steamRunning)
                root.search()
        })
    }

    function launchSteam() {
        Qt.openUrlExternally(root.steamUrl)
        root.launchTimer.restart()
    }

    function search() {
        if (!root.steamRunning) {
            root.refreshSteam(() => {
                if (root.steamRunning)
                    root.search()
            })
            return
        }
        root.searching = true
        root.fetchPage(1, true)
    }

    function changePage(pageNumber) {
        if (root.browseLoading)
            return
        root.fetchPage(pageNumber + 1, false)
    }

    function fetchPage(page, isNewSearch) {
        if (root.browseLoading && page === root.pendingPage && isNewSearch === root.pendingIsSearch)
            return
        root.requestSeq += 1
        const seq = root.requestSeq
        root.pendingPage = page
        root.pendingIsSearch = isNewSearch
        root.model.setPage(page)
        root.browseLoading = true
        root.searchError = ""
        const params = Query.queryParams({
            searchText: root.searchText,
            requiredTags: root.tagsSource ? (root.tagsSource.requiredTags || []) : root.requiredTags,
            excludedTags: root.tagsSource ? (root.tagsSource.excludedTags || []) : root.excludedTags,
            sortOrder: root.sortOrder,
            itemType: root.itemType,
            pageSize: root.pageSize,
            infiniteScroll: root.infiniteScroll,
            page: page
        })
        root.calls.call("query", [params], (result, error) => {
            root.onPageResult(seq, page, isNewSearch, result, error)
        })
    }

    function onPageResult(seq, page, isNewSearch, result, error) {
        if (seq !== root.requestSeq)
            return
        root.pendingPage = 0
        root.pendingIsSearch = false
        if (isNewSearch)
            root.searching = false

        if (error) {
            root.searchError = error
            const key = isNewSearch ? "playlist.messages.errorSearching" : "playlist.messages.errorBrowsing"
            root.toast(root.t(key, { message: error }), "error")
            if (Query.isSteamOfflineError(error))
                root.steamRunning = false
            if (!root.infiniteScroll && root.lastTotalItems > 0)
                root.model.setResults([], root.lastTotalItems, false)
            root.browseLoading = false
            return
        }

        root.lastTotalItems = result.total || 0
        root.model.setResults(result.items || [], result.total || 0, root.infiniteScroll && page > 1)
        root.browseLoading = false
        if (root.model.count === 0)
            console.warn("Workshop query returned no items: page=" + page + " total=" + (result.total || 0)
                         + " sort=" + root.sortOrder + " type=" + root.itemType)
    }

    Component.onCompleted: {
        root.model.itemsPerPage = root.itemsPerPage
        if (root.workshopFilters)
            root.workshopFilters.load()
        else
            root.filtersLoaded = true
        root.refreshSteam(() => root.maybeSearchInitial())
    }
}
