pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Features.Wallpaper
import LwpeGui.Theme
import LwpeGui.Features.Sidebar
import LwpeGui.Layout
import "../Wallpaper/Strings.js" as Strings
import "../Wallpaper/WorkshopMenu.js" as WorkshopMenu

Item {
    id: root

    // ============================
    // Config
    // ============================
    required property var model
    required property var store
    property var i18n: null
    property var screens: null
    property var themes: null
    property var markup: null
    property var settings: null
    property bool browseLoading: false
    property bool infiniteScroll: false
    property string viewMode: "grid"
    property int currentPage: 0
    property int itemsPerPage: 50
    property int totalItems: 0
    property bool hasMore: false
    property string errorMessage: ""
    readonly property int gridItemSize: 170
    readonly property int gridGap: 5
    readonly property int listItemHeight: 144
    readonly property int listGap: 10
    readonly property int scrollPadding: 10
    readonly property int loadMoreThreshold: 300
    readonly property int paginationMargin: 5
    readonly property int loaderHeight: 60
    readonly property int loaderGap: 10
    readonly property int loaderIconSize: 20
    readonly property int loaderBorderWidth: 2
    readonly property int loaderTextSize: 14
    readonly property int resultsOffsetY: 20
    readonly property int resultsDelay: 100
    readonly property int resultsDuration: 400
    readonly property bool showResults: root.model.count > 0 && !(root.browseLoading && root.currentPage === 0)
    readonly property int loadingSpinnerSize: 40
    readonly property int loadingSpinnerBorderWidth: 4
    readonly property int loadingGap: 16
    readonly property int loadingTextSize: 16
    readonly property string pageLoadingText: Strings.tr(root.i18n, "workshop.browse.page", { page: root.currentPage + 1 })
    readonly property bool showLoading: root.browseLoading && (!root.infiniteScroll || root.currentPage === 0) && !(root.activeTransition.awaitingData && root.showResults)
    readonly property string transitionLoadingText: root.browseLoading ? root.pageLoadingText : ""
    readonly property bool showMoreLoader: root.infiniteScroll && root.browseLoading && root.currentPage > 0
    readonly property bool showPagination: !root.infiniteScroll && (root.model.count > 0 || root.browseLoading || root.totalItems > 0 || root.currentPage > 0)
    readonly property bool showEmpty: !root.browseLoading && root.model.count === 0
    readonly property bool showError: root.errorMessage !== ""
    property string displayedMode: ""
    property string pendingMode: ""
    property bool viewSwitching: false
    readonly property string effectiveMode: root.displayedMode !== "" ? root.displayedMode : root.viewMode
    readonly property var activeFlick: root.effectiveMode === "grid" ? gridView.grid : listView.list
    readonly property var activeTransition: root.effectiveMode === "grid" ? gridView : listView

    // ============================
    // State
    // ============================
    signal pageRequested(int pageNumber)
    signal retryRequested()

    property string selectedItemId: ""
    property int _pendingPage: -1
    property int _queuedPage: -1
    readonly property bool dynamicSidebarTheme: root.settings ? root.settings.dynamicSidebarTheme : false
    readonly property var sidebarTokens: {
        if (!root.themes)
            return ({})
        root.themes.revision
        return root.themes.tokensFor(root.displayedWallpaper ? root.displayedWallpaper.previewUrl : "", root.dynamicSidebarTheme)
    }
    readonly property var sidebarMarkup: root.markup
    readonly property bool steamRunning: root.store && root.store.steam ? root.store.steam.available : true
    readonly property var selectedWallpaper: root.wallpaperFor(root.selectedItemId)
    readonly property var displayedWallpaper: root.wallpaperFor(workshopSidebar.displayedContentKey)

    onSelectedItemIdChanged: root.revealOnPick(root.selectedItemId)

    Component.onCompleted: {
        root.displayedMode = root.viewMode
        Qt.callLater(() => root.activeTransition.beginViewEnter())
    }

    // ============================
    // Helpers
    // ============================
    function revealOnPick(folder) {
        if (!folder || folder === SidebarState.lastPickedFolder)
            return
        SidebarState.lastPickedFolder = folder
        Navigation.sidebarHidden = false
    }

    function handleItemSelect(fileId) {
        root.selectedItemId = fileId
    }

    function clearSelection() {
        root.selectedItemId = ""
    }

    function requestViewMode(mode) {
        if (mode === root.effectiveMode && !root.viewSwitching)
            return
        root.pendingMode = mode
        if (!root.viewSwitching)
            root.startViewExit()
    }

    function startViewExit() {
        root.viewSwitching = true
        root.activeTransition.beginViewExit()
    }

    function handleViewExitFinished(mode) {
        if (mode !== root.effectiveMode)
            return
        const target = root.pendingMode !== "" ? root.pendingMode : root.viewMode
        root.pendingMode = ""
        root.displayedMode = target
        const next = root.activeTransition
        Qt.callLater(() => next.beginViewEnter())
    }

    function handleViewEnterFinished(mode) {
        if (mode !== root.effectiveMode)
            return
        root.viewSwitching = false
        if (root.pendingMode !== "" && root.pendingMode !== root.effectiveMode) {
            root.startViewExit()
            return
        }
        root.pendingMode = ""
        if (root._queuedPage >= 0) {
            const pageNumber = root._queuedPage
            root._queuedPage = -1
            root.requestPage(pageNumber)
        }
    }

    function menuLabel(key, params) {
        return Strings.tr(root.i18n, key, params);
    }

    function workshopMenuItems(fileId) {
        const state = root.store.stateFor(fileId);
        const items = [];
        if (state.isDownloaded)
            items.push({ label: root.menuLabel("sidebar.apply"), icon: "desktop_windows", disabled: !root.screens, action: () => root.screens.apply(fileId) });
        else if (state.isDownloading)
            items.push({ label: root.menuLabel("workshop.actions.downloading", {percent: state.percent}), icon: "download", disabled: true });
        else
            items.push({ label: root.menuLabel("workshop.actions.subscribe"), icon: "download", action: () => root.store.subscribe(fileId) });
        items.push(
            { divider: true },
            WorkshopMenu.viewPageItem(root.menuLabel("wallpaper.menu.viewWorkshop"), fileId, url => Qt.openUrlExternally(url), true)
        );
        if (state.isSubscribed)
            items.push({ divider: true }, { label: root.menuLabel("workshop.actions.unsubscribe"), icon: "delete", danger: true, action: () => root.store.unsubscribe(fileId) });
        return items;
    }

    function openCardMenu(fileId, title, x, y) {
        if (root.i18n === null)
            return;
        Overlays.showContextMenu(x, y, root.workshopMenuItems(fileId), title);
    }

    function wallpaperFor(fileId) {
        if (!fileId)
            return null
        for (let i = 0; i < workshopRows.count; i++) {
            const row = workshopRows.itemAt(i)
            if (row.fileId === fileId) {
                return {
                    id: row.fileId,
                    isWorkshop: true,
                    installDate: 0,
                    previewUrl: row.previewUrl,
                    projectData: {
                        title: row.title,
                        description: row.description,
                        tags: row.tags || [],
                        views: row.views,
                        subscriptions: row.subscriptions,
                        favorited: row.favorites,
                        time_created: row.timeCreated,
                        time_updated: row.timeUpdated,
                        creator: row.author,
                        author: row.author,
                        file_size: row.fileSize,
                        fileSize: row.fileSize,
                        numUpvotes: row.numUpvotes,
                        approved: row.approved
                    }
                }
            }
        }
        return null
    }

    function requestPage(pageNumber) {
        if (root.viewSwitching) {
            root._queuedPage = pageNumber
            return
        }
        if (root.infiniteScroll || root.model.count === 0 || !root.activeTransition.transitionEnabled || root.browseLoading) {
            root.pageRequested(pageNumber)
            return
        }
        root._pendingPage = pageNumber
        root.activeTransition.beginExit()
    }

    function loadMoreIfNearEnd() {
        const flick = root.activeFlick
        if (!root.infiniteScroll || root.browseLoading || !root.hasMore)
            return
        const remaining = flick.contentHeight - flick.contentY - flick.height
        if (remaining < root.loadMoreThreshold)
            root.pageRequested(root.currentPage + 1)
    }

    // ============================
    // Main logic
    // ============================
    Connections {
        target: root.activeFlick

        function onContentYChanged() {
            root.loadMoreIfNearEnd()
        }
    }

    Connections {
        target: root.model

        function onModelReset() {
            root.clearSelection()
            if (!root.infiniteScroll && root.currentPage === 0)
                root.activeFlick.positionViewAtBeginning()
        }
    }

    Connections {
        target: root

        function onViewModeChanged() {
            root.requestViewMode(root.viewMode)
        }
    }

    Connections {
        target: gridView

        function onViewExitFinished() {
            root.handleViewExitFinished("grid")
        }

        function onViewEnterFinished() {
            root.handleViewEnterFinished("grid")
        }
    }

    Connections {
        target: listView

        function onViewExitFinished() {
            root.handleViewExitFinished("list")
        }

        function onViewEnterFinished() {
            root.handleViewEnterFinished("list")
        }
    }

    Connections {
        target: root.activeTransition

        function onExitFinished() {
            if (root._pendingPage < 0)
                return
            const pageNumber = root._pendingPage
            root._pendingPage = -1
            root.pageRequested(pageNumber)
        }
    }

    Item {
        visible: false

        Repeater {
            id: workshopRows

            model: root.model

            delegate: Item {
                required property string fileId
                required property string title
                required property string description
                required property string previewUrl
                required property var tags
                required property var subscriptions
                required property var views
                required property bool approved
                required property var timeCreated
                required property var timeUpdated
                required property var favorites
                required property string author
                required property var fileSize
                required property var numUpvotes
            }
        }
    }

    Component {
        id: workshopActionsComponent

        WorkshopActions {
            tokens: root.sidebarTokens
            i18n: root.i18n
            workshop: root.store
            wallpaperId: workshopSidebar.displayedContentKey
            isWorkshop: true
            canSubscribe: true
            steamRunning: root.steamRunning
        }
    }

    Component {
        id: workshopContentComponent

        WorkshopItemContent {
            wallpaper: root.displayedWallpaper
            tokens: root.sidebarTokens
            i18n: root.i18n
            markup: root.sidebarMarkup
            fileSize: 0
        }
    }

    Component {
        id: applyComponent

        ApplyButton {
            tokens: root.sidebarTokens
            screens: root.screens
            i18n: root.i18n
            wallpaperId: workshopSidebar.displayedContentKey
            isWorkshop: true
            workshop: root.store
        }
    }

    Row {
        anchors.fill: parent
        spacing: 0

        Item {
            id: browseContent

            width: parent.width - workshopSidebar.width
            height: parent.height

    Item {
        id: scrollArea

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: root.showPagination ? pagination.top : parent.bottom

        Item {
            id: results

            objectName: "results"
            width: parent.width
            height: parent.height
            y: root.resultsOffsetY
            opacity: 0
            visible: root.showResults

            onVisibleChanged: {
                if (visible) {
                    results.y = root.resultsOffsetY
                    results.opacity = 0
                    resultsEnter.restart()
                }
            }

            Component.onCompleted: {
                if (visible)
                    resultsEnter.restart()
            }

            ParallelAnimation {
                id: resultsEnter

                SequentialAnimation {
                    PauseAnimation {
                        duration: Theme.duration(root.resultsDelay)
                    }
                    ParallelAnimation {
                        EasedAnimation {
                            target: results
                            property: "y"
                            from: root.resultsOffsetY
                            to: 0
                            duration: Theme.duration(root.resultsDuration)
                        }
                        EasedAnimation {
                            target: results
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.duration(root.resultsDuration)
                        }
                    }
                }
            }

            VirtualGrid {
                id: gridView

                anchors.fill: parent
                loadingText: root.transitionLoadingText
                visible: root.effectiveMode === "grid"
                model: root.model
                itemWidth: root.gridItemSize
                itemHeight: root.gridItemSize
                gap: root.gridGap
                padding: root.scrollPadding
                warpEnabled: root.settings !== null && root.settings.enableGridWarpAnimation === true && !Theme.performanceMode
                transitionEnabled: true
                viewSwitchEnabled: true
                expectEnter: root.browseLoading && root.currentPage === 0
                delegate: Item {
                    id: gridDelegate

                    required property int index
                    required property string fileId
                    required property string title
                    required property string previewUrl
                    required property bool approved

                    opacity: gridView.enterPending ? 0 : 1
                    scale: gridView.enterPending ? gridView.transitionExitScale : 1
                    width: root.gridItemSize
                    height: root.gridItemSize

                    GridView.onPooled: gridDelegate.visible = false
                    GridView.onReused: gridDelegate.visible = true

                    WallpaperCard {
                        index: gridDelegate.index
                        folderId: gridDelegate.fileId
                        title: gridDelegate.title
                        preview: gridDelegate.previewUrl
                        approved: gridDelegate.approved
                        isWorkshop: true
                        showDownload: true
                        selected: root.selectedItemId === gridDelegate.fileId
                        isSubscribed: root.store.stateFor(gridDelegate.fileId).isSubscribed
                        isDownloaded: root.store.stateFor(gridDelegate.fileId).isDownloaded
                        isDownloading: root.store.stateFor(gridDelegate.fileId).isDownloading
                        percent: root.store.stateFor(gridDelegate.fileId).percent
                        onActivated: root.handleItemSelect(gridDelegate.fileId)
                        onContextMenuRequested: (index, x, y) => root.openCardMenu(gridDelegate.fileId, gridDelegate.title, x, y)
                        onDownloadRequested: root.store.subscribe(gridDelegate.fileId)
                    }
                }
            }

            VirtualList {
                id: listView

                anchors.fill: parent
                loadingText: root.transitionLoadingText
                visible: root.effectiveMode !== "grid"
                model: root.model
                itemHeight: root.listItemHeight
                gap: root.listGap
                padding: root.scrollPadding
                transitionEnabled: true
                viewSwitchEnabled: true
                expectEnter: root.browseLoading && root.currentPage === 0
                delegate: Item {
                    id: listDelegate

                    required property int index
                    required property string fileId
                    required property string title
                    required property string previewUrl
                    required property bool approved
                    required property var tags
                    required property int subscriptions
                    required property int views
                    required property string author
                    required property var fileSize

                    opacity: listView.enterPending ? 0 : 1
                    scale: listView.enterPending ? listView.transitionExitScale : 1
                    width: ListView.view ? ListView.view.width - 2 * root.scrollPadding : 0
                    height: root.listItemHeight

                    WallpaperCardList {
                        anchors.verticalCenter: parent.verticalCenter
                        index: listDelegate.index
                        folderId: listDelegate.fileId
                        title: listDelegate.title
                        preview: listDelegate.previewUrl
                        approved: listDelegate.approved
                        isWorkshop: true
                        showDownload: true
                        tags: listDelegate.tags
                        type: ""
                        author: listDelegate.author
                        views: listDelegate.views
                        subscriptions: listDelegate.subscriptions
                        fileSize: listDelegate.fileSize
                        selected: root.selectedItemId === listDelegate.fileId
                        isSubscribed: root.store.stateFor(listDelegate.fileId).isSubscribed
                        isDownloaded: root.store.stateFor(listDelegate.fileId).isDownloaded
                        isDownloading: root.store.stateFor(listDelegate.fileId).isDownloading
                        percent: root.store.stateFor(listDelegate.fileId).percent
                        onActivated: root.handleItemSelect(listDelegate.fileId)
                        onContextMenuRequested: (index, x, y) => root.openCardMenu(listDelegate.fileId, listDelegate.title, x, y)
                        onDownloadRequested: root.store.subscribe(listDelegate.fileId)
                    }
                }
            }
        }


        StatusState {
            anchors.centerIn: parent
            visible: root.showEmpty
            severity: root.showError ? "error" : "info"
            icon: root.showError ? "warning" : "search_off"
            title: root.showError ? root.errorMessage : Strings.tr(root.i18n, "playlist.messages.noItemsFound")
            actionText: root.showError ? Strings.tr(root.i18n, "ui.retry") : ""
            onActionTriggered: root.retryRequested()
        }

        LoadingIndicator {
            anchors.centerIn: parent
            spinnerSize: root.loadingSpinnerSize
            thickness: root.loadingSpinnerBorderWidth
            gap: root.loadingGap
            textSize: root.loadingTextSize
            text: root.pageLoadingText
            shown: root.showLoading
        }

        Reveal {
            id: moreLoader

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: root.loaderHeight
            hiddenScale: 1
            shown: root.showMoreLoader

            Row {
                width: childrenRect.width
                height: root.loaderIconSize
                anchors.centerIn: parent
                spacing: root.loaderGap

                Spinner {
                    anchors.verticalCenter: parent.verticalCenter
                    spinnerSize: root.loaderIconSize
                    thickness: root.loaderBorderWidth
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Strings.tr(root.i18n, "workshop.browse.loadingMore")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: root.loaderTextSize
                }
            }
        }

        EdgeFadeMask {
            anchors.fill: parent
            source: root.effectiveMode === "grid" ? gridView.grid : listView.list
            maskEnabled: root.settings !== null && root.settings.value("enableScrollMask") === true
            fadeTopPx: 20
            fadeBottomRatio: 0.03
        }
    }

    BrowsePagination {
        id: pagination

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.paginationMargin
        anchors.rightMargin: root.paginationMargin
        anchors.bottomMargin: root.paginationMargin
        visible: root.showPagination
        currentPage: root.currentPage
        totalItems: root.totalItems
        itemsPerPage: root.itemsPerPage
        hasMore: root.hasMore
        isLoading: root.browseLoading
        onPageRequested: (pageNumber) => root.requestPage(pageNumber)
    }

        }

        SidebarShell {
            id: workshopSidebar

            height: parent.height
            hasContent: root.selectedWallpaper !== null
            loading: workshopActionsLoader.status === Loader.Loading
                || workshopContentLoader.status === Loader.Loading
                || applyLoader.status === Loader.Loading
            previewSource: root.displayedWallpaper ? (root.displayedWallpaper.previewUrl || "") : ""
            previewAnimated: root.displayedWallpaper !== null
            contentKey: root.selectedItemId
            onClearRequested: root.clearSelection()
            actions: [Loader {
                id: workshopActionsLoader

                width: parent.width
                height: item ? item.implicitHeight : 0
                active: root.displayedWallpaper !== null && root.i18n !== null
                asynchronous: true
                sourceComponent: workshopActionsComponent
            }]
            content: [Loader {
                id: workshopContentLoader

                width: parent.width
                height: item ? item.implicitHeight : 0
                active: root.displayedWallpaper !== null && root.i18n !== null
                asynchronous: true
                sourceComponent: workshopContentComponent
            }]
            footer: [Loader {
                id: applyLoader

                width: parent.width
                height: item ? item.implicitHeight : 0
                active: root.screens !== null && root.displayedWallpaper !== null && root.i18n !== null
                asynchronous: true
                sourceComponent: applyComponent
            }]
        }
    }
}
