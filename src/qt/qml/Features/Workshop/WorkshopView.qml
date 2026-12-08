import QtQuick
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    required property var steam
    required property var model
    required property var i18n
    property var tagsSource: null
    property var workshopFilters: null
    property var screens: null
    readonly property int contentMargin: 20
    readonly property int sectionGap: 10
    readonly property int enterDelay: 200
    readonly property int enterDuration: 200
    readonly property real enterStartScale: 0.99

    // ============================
    // State
    // ============================
    readonly property alias controller: workshopController
    readonly property alias store: workshopStore
    readonly property alias fallback: steamFallback
    readonly property alias browse: browseTab

    // ============================
    // Main logic
    // ============================
    SteamCall {
        id: steamCalls

        steam: root.steam
    }

    WorkshopStore {
        id: workshopStore

        steam: root.steam
        calls: steamCalls
    }

    WorkshopController {
        id: workshopController

        steam: root.steam
        calls: steamCalls
        store: workshopStore
        model: root.model
        i18n: root.i18n
        tagsSource: root.tagsSource
        workshopFilters: root.workshopFilters
    }

    WorkshopControls {
        id: controls

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.contentMargin
        controller: workshopController
    }

    Item {
        id: contentArea

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.top: controls.bottom
        anchors.leftMargin: root.contentMargin
        anchors.rightMargin: root.contentMargin
        anchors.bottomMargin: root.contentMargin
        anchors.topMargin: root.sectionGap

        SteamFallback {
            id: steamFallback

            anchors.fill: parent
            visible: !workshopController.steamRunning
            reason: root.steam.reason
            searchError: workshopController.searchError
            onLaunchRequested: workshopController.launchSteam()
            onRetryRequested: workshopController.retry()
        }

        BrowseTab {
            id: browseTab

            anchors.fill: parent
            visible: workshopController.steamRunning
            model: root.model
            store: workshopStore
            i18n: root.i18n
            screens: root.screens
            browseLoading: workshopController.browseLoading
            infiniteScroll: workshopController.infiniteScroll
            viewMode: workshopController.viewMode
            currentPage: workshopController.currentPage
            itemsPerPage: workshopController.itemsPerPage
            totalItems: workshopController.totalItems
            hasMore: workshopController.hasMore
            onPageRequested: (pageNumber) => workshopController.changePage(pageNumber)
        }
    }

    SequentialAnimation {
        running: true

        PauseAnimation {
            duration: Theme.duration(root.enterDelay)
        }

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "scale"
                from: root.enterStartScale
                to: 1
                duration: Theme.duration(root.enterDuration)
            }
            NumberAnimation {
                target: root
                property: "opacity"
                from: 0
                to: 1
                duration: Theme.duration(root.enterDuration)
            }
        }
    }
}
