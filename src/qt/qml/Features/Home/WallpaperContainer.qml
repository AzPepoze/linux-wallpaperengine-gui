pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Wpe.Controls
import Wpe.Theme
import Wpe.Features.Wallpaper
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int contentPadding: 40
    readonly property int messageSize: 18
    readonly property int warningGap: 20
    readonly property int warningMargin: 40
    readonly property int emptyPadding: 40

    // ============================
    // Inputs
    // ============================
    required property var i18n
    required property var settings
    required property var library
    required property var wallpapers
    required property string viewMode
    required property string selectedFolder
    property bool sidebarOpen: false

    signal sidebarToggled(bool open)
    signal viewModeRequested(string mode)
    signal folderSelected(string folder)
    signal applyRequested(string folder)

    // ============================
    // State
    // ============================
    readonly property bool hasQuery: library.searchText.trim().length > 0
    readonly property bool showEmpty: !wallpapers.loading && !wallpapers.error && library.count === 0

    // ============================
    // Helpers
    // ============================
    function selectFolder(folder) {
        root.folderSelected(folder);
    }

    function activateFolder(folder) {
        root.selectFolder(folder);
        if (!root.settings.doubleClickApply)
            root.applyRequested(folder);
    }

    // ============================
    // Main logic
    // ============================
    Component {
        id: gridDelegate

        WallpaperCard {
            id: card

            selected: root.selectedFolder === card.folderId
            inPlaylist: false
            isSubscribed: false
            isDownloaded: false
            isDownloading: false
            onActivated: root.activateFolder(card.folderId)
            onDoubleActivated: {
                if (root.settings.doubleClickApply)
                    root.applyRequested(card.folderId);
            }
        }
    }

    Component {
        id: listDelegate

        WallpaperCardList {
            id: card

            selected: root.selectedFolder === card.folderId
            inPlaylist: false
            isSubscribed: false
            isDownloaded: false
            isDownloading: false
            onActivated: root.activateFolder(card.folderId)
            onDoubleActivated: {
                if (root.settings.doubleClickApply)
                    root.applyRequested(card.folderId);
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 15

        WallpaperToolbar {
            Layout.fillWidth: true
            i18n: root.i18n
            viewMode: root.viewMode
            sortMethod: root.library.sortMethod
            searchText: root.library.searchText
            onSearchSubmitted: (text) => root.library.searchText = text
            onSortRequested: (method) => root.library.sortMethod = method
            onViewModeRequested: (mode) => root.viewModeRequested(mode)
            sidebarOpen: root.sidebarOpen
            onSidebarToggled: (open) => root.sidebarToggled(open)
            onRefreshRequested: root.wallpapers.reload()
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            PathWarning {
                visible: !root.wallpapers.workshopPathValid
                type: "workshop"
                i18n: root.i18n
            }

            PathWarning {
                visible: root.wallpapers.workshopPathValid && !root.wallpapers.wallpaperEnginePathValid
                type: "assets"
                i18n: root.i18n
            }

            Text {
                anchors.centerIn: parent
                visible: root.wallpapers.loading
                text: "Loading..."
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.messageSize
            }

            Text {
                anchors.centerIn: parent
                visible: !root.wallpapers.loading && root.wallpapers.error.length > 0
                text: root.wallpapers.error
                color: Theme.errorColor
                font.family: Theme.fontFamily
                font.pixelSize: root.messageSize
            }

            Loader {
                anchors.fill: parent
                active: root.wallpapers.workshopPathValid && !root.wallpapers.loading && root.library.count > 0
                sourceComponent: root.viewMode === "grid" ? gridView : listView
            }

            Component {
                id: gridView

                WallpaperItemGrid {
                    model: root.library
                    delegateFactory: gridDelegate
                    performanceMode: Theme.performanceMode
                    warpEnabled: root.settings.enableGridWarpAnimation
                }
            }

            Component {
                id: listView

                WallpaperItemList {
                    model: root.library
                    delegateFactory: listDelegate
                }
            }

            EmptyState {
                anchors.centerIn: parent
                visible: root.wallpapers.workshopPathValid && !root.wallpapers.loading && !root.wallpapers.error.length && root.library.count === 0
                icon: root.hasQuery ? "search_off" : "wallpaper"
                title: root.hasQuery ? Strings.tr(root.i18n, "wallpaper.search.noResults") : "No wallpapers found matching filters."
                description: root.hasQuery ? Strings.tr(root.i18n, "wallpaper.search.noResultsHint") : ""
            }
        }
    }
}
