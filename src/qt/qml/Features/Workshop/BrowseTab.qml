pragma ComponentBehavior: Bound

import QtQuick
import Wpe.Controls
import Wpe.Features.Wallpaper
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    required property var model
    required property var store
    property bool browseLoading: false
    property bool infiniteScroll: false
    property string viewMode: "grid"
    property int currentPage: 0
    property int itemsPerPage: 50
    property int totalItems: 0
    property bool hasMore: false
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
    readonly property int loadingSpinnerSize: 40
    readonly property int loadingSpinnerBorderWidth: 4
    readonly property int loadingGap: 16
    readonly property int loadingTextSize: 16
    readonly property int loaderTextSize: 14
    readonly property int resultsOffsetY: 20
    readonly property int resultsDelay: 100
    readonly property int resultsDuration: 400
    readonly property bool showResults: root.model.count > 0 && !(root.browseLoading && root.currentPage === 0)
    readonly property bool showLoading: root.browseLoading && (!root.infiniteScroll || root.currentPage === 0)
    readonly property bool showMoreLoader: root.infiniteScroll && root.browseLoading && root.currentPage > 0
    readonly property bool showPagination: !root.infiniteScroll && (root.model.count > 0 || root.browseLoading)
    readonly property var activeFlick: root.viewMode === "grid" ? gridView.grid : listView.list

    // ============================
    // State
    // ============================
    signal pageRequested(int pageNumber)

    // ============================
    // Helpers
    // ============================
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
            if (!root.infiniteScroll && root.currentPage === 0)
                root.activeFlick.positionViewAtBeginning()
        }
    }

    Item {
        id: scrollArea

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: root.showPagination ? pagination.top : parent.bottom

        Item {
            id: results

            anchors.fill: parent
            visible: root.showResults

            onVisibleChanged: {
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
                        NumberAnimation {
                            target: results
                            property: "y"
                            from: root.resultsOffsetY
                            to: 0
                            duration: Theme.duration(root.resultsDuration)
                        }
                        NumberAnimation {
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
                visible: root.viewMode === "grid"
                model: root.model
                itemWidth: root.gridItemSize
                itemHeight: root.gridItemSize
                gap: root.gridGap
                padding: root.scrollPadding
                delegate: Item {
                    id: gridDelegate

                    required property int index
                    required property string fileId
                    required property string title
                    required property string previewUrl
                    required property bool approved

                    width: root.gridItemSize
                    height: root.gridItemSize

                    WallpaperCard {
                        index: gridDelegate.index
                        folderId: gridDelegate.fileId
                        title: gridDelegate.title
                        preview: gridDelegate.previewUrl
                        approved: gridDelegate.approved
                        isWorkshop: true
                        isSubscribed: root.store.stateFor(gridDelegate.fileId).isSubscribed
                        isDownloaded: root.store.stateFor(gridDelegate.fileId).isDownloaded
                        isDownloading: root.store.stateFor(gridDelegate.fileId).isDownloading
                        percent: root.store.stateFor(gridDelegate.fileId).percent
                        onDownloadRequested: root.store.subscribe(gridDelegate.fileId)
                    }
                }
            }

            VirtualList {
                id: listView

                anchors.fill: parent
                visible: root.viewMode !== "grid"
                model: root.model
                itemHeight: root.listItemHeight
                gap: root.listGap
                padding: root.scrollPadding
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
                        tags: listDelegate.tags
                        type: ""
                        views: listDelegate.views
                        subscriptions: listDelegate.subscriptions
                        isSubscribed: root.store.stateFor(listDelegate.fileId).isSubscribed
                        isDownloaded: root.store.stateFor(listDelegate.fileId).isDownloaded
                        isDownloading: root.store.stateFor(listDelegate.fileId).isDownloading
                        percent: root.store.stateFor(listDelegate.fileId).percent
                        onDownloadRequested: root.store.subscribe(listDelegate.fileId)
                    }
                }
            }
        }

        Column {
            height: childrenRect.height
            id: loading

            anchors.centerIn: parent
            visible: root.showLoading
            spacing: root.loadingGap

            Spinner {
                anchors.horizontalCenter: parent.horizontalCenter
                spinnerSize: root.loadingSpinnerSize
                thickness: root.loadingSpinnerBorderWidth
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Page " + (root.currentPage + 1)
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.loadingTextSize
            }
        }

        Item {
            id: moreLoader

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: root.loaderHeight
            visible: root.showMoreLoader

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
                    text: "Loading more..."
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: root.loaderTextSize
                }
            }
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
        onPageRequested: (pageNumber) => root.pageRequested(pageNumber)
    }
}
