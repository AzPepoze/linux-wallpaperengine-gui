pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Wpe.Controls
import Wpe.Features.Filter
import Wpe.Features.Playlist
import Wpe.Features.Wallpaper
import Wpe.Layout
import Wpe.Theme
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
    readonly property int skeletonCardSize: 170
    readonly property int skeletonGap: 5
    readonly property int skeletonCount: 24
    readonly property int skeletonPadding: 10
    readonly property string defaultWallpaperFile: "scene.pkg"
    readonly property string workshopPageUrl: "https://steamcommunity.com/sharedfiles/filedetails/?id="

    // ============================
    // Inputs
    // ============================
    required property var i18n
    required property var settings
    required property var library
    required property var wallpapers
    required property var playlists
    required property string viewMode
    required property string selectedFolder
    property bool sidebarOpen: false
    property var steam: null
    property var desktop: null

    signal sidebarToggled(bool open)
    signal viewModeRequested(string mode)
    signal folderSelected(string folder)
    signal applyRequested(string folder)
    signal playlistAddRequested(string folder)

    // ============================
    // State
    // ============================
    property bool showFilterPanel: false
    property int playlistRevision: 0
    readonly property bool hasQuery: library.searchText.trim().length > 0
    readonly property bool showEmpty: !wallpapers.loading && !wallpapers.error && library.count === 0
    readonly property var activePlaylist: PlaylistState.findActive(root.playlists, String(root.settings.value(PlaylistState.keyPlaylist) || ""), root.playlistRevision)

    // ============================
    // Helpers
    // ============================
    function selectFolder(folder) {
        root.folderSelected(folder);
    }

    function activateFolder(folder) {
        if (Navigation.showPlaylistManager) {
            root.playlistAddRequested(folder);
            return;
        }
        root.selectFolder(folder);
        if (!root.settings.doubleClickApply)
            root.applyRequested(folder);
    }

    function inActivePlaylist(folderId) {
        if (root.activePlaylist === null)
            return false;
        return root.playlistIncludes(root.activePlaylist, folderId);
    }

    function openSettings() {
        Navigation.setView("settings");
    }

    function menuLabel(key) {
        return Strings.tr(root.i18n, key);
    }

    function playlistIncludes(playlist, folderId) {
        return (playlist.items || []).some(item => String(item).includes(folderId));
    }

    function playlistMenuItem(playlists, folderId, folderPath) {
        return {
            label: root.menuLabel("wallpaper.menu.addToPlaylist"),
            icon: "playlist_add",
            subMenu: playlists.map(playlist => ({
                label: playlist.name,
                icon: "queue_music",
                disabled: root.playlistIncludes(playlist, folderId),
                action: () => root.playlists.toggleWallpaper(playlist.name, folderId, folderPath, root.defaultWallpaperFile)
            }))
        };
    }

    function cardMenuItems(folderId, folderPath, isWorkshop) {
        const items = [
            { label: root.menuLabel("sidebar.apply"), icon: "desktop_windows", action: () => root.applyRequested(folderId) },
            { divider: true }
        ];
        const playlists = root.playlists.summaries();
        if (playlists.length > 0)
            items.push(root.playlistMenuItem(playlists, folderId, folderPath), { divider: true });
        items.push(
            { label: root.menuLabel("wallpaper.menu.openFolder"), icon: "folder_open", disabled: !root.desktop, action: () => root.desktop.openPath(folderPath) },
            { label: root.menuLabel("wallpaper.menu.copyPath"), icon: "content_copy", disabled: true }
        );
        if (isWorkshop)
            items.push(
                { divider: true },
                { label: root.menuLabel("wallpaper.menu.viewWorkshop"), icon: "open_in_new", disabled: !root.desktop, action: () => root.desktop.openUrl(root.workshopPageUrl + folderId) },
                { label: root.menuLabel("workshop.actions.unsubscribe"), icon: "delete", danger: true, disabled: !root.steam, action: () => root.steam.unsubscribe(folderId) }
            );
        return items;
    }

    function openCardMenu(card, x, y) {
        Overlays.showContextMenu(x, y, root.cardMenuItems(card.folderId, card.folderPath, card.isWorkshop), card.title);
    }

    // ============================
    // Main logic
    // ============================
    Component {
        id: gridDelegate

        WallpaperCard {
            id: card

            required property string folderPath

            selected: root.selectedFolder === card.folderId
            inPlaylist: root.inActivePlaylist(card.folderId)
            isSubscribed: false
            isDownloaded: false
            isDownloading: false
            onContextMenuRequested: (index, x, y) => root.openCardMenu(card, x, y)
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

            required property string folderPath

            selected: root.selectedFolder === card.folderId
            inPlaylist: root.inActivePlaylist(card.folderId)
            isSubscribed: false
            isDownloaded: false
            isDownloading: false
            onContextMenuRequested: (index, x, y) => root.openCardMenu(card, x, y)
            onActivated: root.activateFolder(card.folderId)
            onDoubleActivated: {
                if (root.settings.doubleClickApply)
                    root.applyRequested(card.folderId);
            }
        }
    }

    Connections {
        target: root.playlists

        function onPlaylistsChanged() {
            root.playlistRevision += 1;
        }
    }

    Connections {
        target: root.settings

        function onValueChanged(key, value) {
            if (key === root.keyPlaylist)
                root.playlistRevision += 1;
        }

        function onLoaded() {
            root.playlistRevision += 1;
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
            activeTitle: root.wallpapers.titleFor(root.wallpapers.activeId)
            showFilterPanel: root.showFilterPanel
            showPlaylistManager: Navigation.showPlaylistManager
            showDisplayManager: Navigation.showDisplayManager
            sidebarOpen: root.sidebarOpen
            onSidebarToggled: (open) => root.sidebarToggled(open)
            onPlaylistToggled: (open) => {
                Navigation.showPlaylistManager = open;
                if (open)
                    root.playlists.reload();
            }
            onFilterToggled: (open) => root.showFilterPanel = open
            onDisplayToggled: (open) => Navigation.showDisplayManager = open
            onRefreshRequested: root.wallpapers.reload()
        }

        Row {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            FilterPanel {
                id: filterPanel

                height: parent.height
                filterModel: root.library
                i18n: root.i18n
                show: root.showFilterPanel
                onCloseRequested: root.showFilterPanel = false
            }

            Item {
                width: parent.width - filterPanel.width
                height: parent.height

                PathWarning {
                    visible: !root.wallpapers.workshopPathValid
                    type: "workshop"
                    i18n: root.i18n
                    onActionRequested: root.openSettings()
                }

                PathWarning {
                    visible: root.wallpapers.workshopPathValid && !root.wallpapers.wallpaperEnginePathValid
                    type: "assets"
                    delay: 100
                    i18n: root.i18n
                    onActionRequested: root.openSettings()
                }

                Item {
                    id: homeSkeleton

                    objectName: "homeLoadingSkeleton"

                    anchors.fill: parent
                    visible: root.wallpapers.loading && root.library.count === 0

                    Flow {
                        anchors.fill: parent
                        anchors.margins: root.skeletonPadding
                        spacing: root.skeletonGap

                        Repeater {
                            model: root.skeletonCount

                            LoadingSkeleton {
                                width: root.skeletonCardSize
                                height: root.skeletonCardSize
                                radius: Theme.radiusXl
                            }
                        }
                    }

                    Spinner {
                        anchors.centerIn: parent
                    }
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
                    id: wallpaperGrid

                    objectName: "wallpaperGrid"

                    anchors.fill: parent
                    active: root.wallpapers.workshopPathValid && root.library.count > 0
                    sourceComponent: root.viewMode === "grid" ? gridView : listView
                }

                EdgeFadeMask {
                    source: wallpaperGrid.item
                    maskEnabled: root.settings.value("enableScrollMask") === true
                    anchors.fill: wallpaperGrid
                    fadeTopPx: 20
                    fadeBottomRatio: 0.03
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
}
