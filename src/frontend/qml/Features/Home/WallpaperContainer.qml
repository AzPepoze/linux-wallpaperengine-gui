pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import LwpeGui.Controls
import LwpeGui.Features.Filter
import LwpeGui.Features.Playlist
import LwpeGui.Features.Wallpaper
import LwpeGui.Layout
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings
import "../Wallpaper/WorkshopMenu.js" as WorkshopMenu

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property string defaultWallpaperFile: "scene.pkg"

    // ============================
    // Inputs
    // ============================
    required property var i18n
    required property var settings
    required property var library
    required property var wallpapers
    required property var playlists
    required property var playlistController
    required property string viewMode
    required property string selectedFolder
    property bool sidebarOpen: false
    property var steam: null
    property var desktop: null
    property bool engineMissing: false

    signal sidebarToggled(bool open)
    signal viewModeRequested(string mode)
    signal folderSelected(string folder)
    signal applyRequested(string folder)

    // ============================
    // State
    // ============================
    property bool showFilterPanel: false
    readonly property bool hasQuery: library.searchText.trim().length > 0
    readonly property bool showEmpty: !wallpapers.loading && !wallpapers.error && library.count === 0
    readonly property bool playlistOpen: Navigation.showPlaylistManager && !root.playlists.configMissing
    readonly property string ringName: root.playlistOpen ? root.playlistController.openName : root.playlistController.playingName
    readonly property var ringPlaylist: PlaylistState.findActive(root.playlists, root.ringName, root.playlistController.playlistRevision)
    readonly property real libraryScrolled: wallpaperGrid.item === null ? 0 : wallpaperGrid.item.scrolled
    readonly property real headerSpace: root.playlistOpen ? playlistHeader.height : 0
    property string displayedMode: ""
    property string pendingMode: ""
    property bool viewSwitching: false
    readonly property string effectiveMode: root.displayedMode !== "" ? root.displayedMode : root.viewMode

    // ============================
    // Helpers
    // ============================
    function selectFolder(folder) {
        root.folderSelected(folder);
    }

    function activateFolder(folder) {
        if (root.playlistOpen) {
            root.playlistController.addWallpaper(folder);
            return;
        }
        root.selectFolder(folder);
        if (!root.settings.doubleClickApply)
            root.applyRequested(folder);
    }

    function inActivePlaylist(folderId) {
        if (root.ringPlaylist === null)
            return false;
        return root.playlistIncludes(root.ringPlaylist, folderId);
    }

    function forwardWheel(event) {
        if (wallpaperGrid.item !== null)
            wallpaperGrid.item.forwardWheel(event);
    }

    function scrollLibraryToTop() {
        if (wallpaperGrid.item !== null)
            wallpaperGrid.item.scrollToTop();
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
                WorkshopMenu.viewPageItem(root.menuLabel("wallpaper.menu.viewWorkshop"), folderId, url => root.desktop.openUrl(url), Boolean(root.desktop)),
                { label: root.menuLabel("workshop.actions.unsubscribe"), icon: "delete", danger: true, disabled: !root.steam, action: () => root.steam.unsubscribe(folderId) }
            );
        return items;
    }

    function openCardMenu(card, x, y) {
        Overlays.showContextMenu(x, y, root.cardMenuItems(card.folderId, card.folderPath, card.isWorkshop), card.title);
    }

    function requestViewMode(mode) {
        if (mode === root.effectiveMode && !root.viewSwitching)
            return;
        root.pendingMode = mode;
        if (!root.viewSwitching)
            root.startViewExit();
    }

    function startViewExit() {
        const item = wallpaperGrid.item;
        if (item === null || typeof item.beginViewExit !== "function") {
            root.swapView();
            return;
        }
        root.viewSwitching = true;
        item.beginViewExit();
    }

    function swapView() {
        const target = root.pendingMode !== "" ? root.pendingMode : root.viewMode;
        const current = root.effectiveMode;
        root.pendingMode = "";
        root.displayedMode = target;
        if (target === current) {
            const item = wallpaperGrid.item;
            if (item !== null && typeof item.beginViewEnter === "function")
                Qt.callLater(() => item.beginViewEnter());
            else
                root.viewSwitching = false;
        }
    }

    function handleViewEnterFinished() {
        root.viewSwitching = false;
        if (root.pendingMode !== "" && root.pendingMode !== root.effectiveMode)
            root.startViewExit();
        else
            root.pendingMode = "";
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
            activeTitle: root.wallpapers.activeTitle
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

            PlaylistSideList {
                id: sideList

                height: parent.height
                controller: root.playlistController
                shown: root.playlistOpen
            }

            Item {
                id: content

                width: parent.width - filterPanel.width - sideList.width
                height: parent.height
                clip: true

                EngineMissing {
                    anchors.centerIn: parent
                    visible: root.engineMissing
                    i18n: root.i18n
                    desktop: root.desktop
                    onOpenSettingsRequested: root.openSettings()
                }

                StatusState {
                    anchors.centerIn: parent
                    visible: !root.engineMissing && !root.wallpapers.loading && !root.wallpapers.workshopPathValid
                    severity: "error"
                    icon: "warning"
                    title: Strings.tr(root.i18n, "warnings.path.workshopTitle")
                    message: Strings.tr(root.i18n, "warnings.path.workshopDesc")
                    actionText: Strings.tr(root.i18n, "warnings.path.workshopAction")
                    onActionTriggered: root.openSettings()
                }

                StatusState {
                    anchors.centerIn: parent
                    visible: !root.engineMissing && !root.wallpapers.loading && root.wallpapers.workshopPathValid && !root.wallpapers.wallpaperEnginePathValid && root.wallpapers.error.length === 0 && root.library.count === 0
                    severity: "warn"
                    title: Strings.tr(root.i18n, "warnings.path.assetsTitle")
                    message: Strings.tr(root.i18n, "warnings.path.assetsDesc")
                    actionText: Strings.tr(root.i18n, "warnings.path.assetsAction")
                    onActionTriggered: root.openSettings()
                }

                Spinner {
                    objectName: "homeLoadingSpinner"
                    anchors.centerIn: parent
                    shown: !root.engineMissing && root.wallpapers.loading && root.library.count === 0
                }

                StatusState {
                    anchors.centerIn: parent
                    visible: !root.engineMissing && !root.wallpapers.loading && root.wallpapers.workshopPathValid && root.wallpapers.error.length > 0
                    severity: "error"
                    title: root.wallpapers.error
                    actionText: Strings.tr(root.i18n, "ui.retry")
                    onActionTriggered: root.wallpapers.reload()
                }

                Loader {
                    id: wallpaperGrid

                    objectName: "wallpaperGrid"

                    anchors.fill: parent
                    active: !root.engineMissing && root.wallpapers.workshopPathValid && root.library.count > 0
                    sourceComponent: root.effectiveMode === "grid" ? gridView : listView
                    onLoaded: {
                        if (root.displayedMode === "")
                            root.displayedMode = root.viewMode;
                        const loadedItem = wallpaperGrid.item;
                        if (loadedItem !== null && typeof loadedItem.beginViewEnter === "function")
                            Qt.callLater(() => loadedItem.beginViewEnter());
                    }
                }

                Connections {
                    target: wallpaperGrid.item

                    function onViewExitFinished() {
                        root.swapView();
                    }

                    function onViewEnterFinished() {
                        root.handleViewEnterFinished();
                    }
                }

                Connections {
                    target: root

                    function onViewModeChanged() {
                        root.requestViewMode(root.viewMode);
                    }
                }

                EdgeFadeMask {
                    source: wallpaperGrid.item
                    maskEnabled: root.settings.value("enableScrollMask") === true
                    anchors.fill: wallpaperGrid
                    visible: !root.engineMissing
                    fadeTopPx: 20
                    fadeBottomRatio: 0.03
                }

                PlaylistHeader {
                    id: playlistHeader

                    controller: root.playlistController
                    shown: root.playlistOpen && !root.engineMissing
                    scrolled: root.libraryScrolled
                    selectedFolder: root.selectedFolder
                    y: -Math.min(root.libraryScrolled, playlistHeader.height)
                    onWheeled: (event) => root.forwardWheel(event)
                }

                PlaylistStickyBar {
                    id: stickyBar

                    controller: root.playlistController
                    shown: root.playlistOpen && !root.engineMissing
                    scrolled: root.libraryScrolled
                    onEditRequested: root.scrollLibraryToTop()
                    onWheeled: (event) => root.forwardWheel(event)
                }

                Component {
                    id: gridView

                    WallpaperItemGrid {
                        model: root.library
                        delegateFactory: gridDelegate
                        performanceMode: Theme.performanceMode
                        warpEnabled: root.settings.enableGridWarpAnimation
                        headerSpace: root.headerSpace
                    }
                }

                Component {
                    id: listView

                    WallpaperItemList {
                        model: root.library
                        delegateFactory: listDelegate
                        headerSpace: root.headerSpace
                    }
                }

                StatusState {
                    anchors.centerIn: parent
                    visible: !root.engineMissing && root.wallpapers.workshopPathValid && root.wallpapers.wallpaperEnginePathValid && !root.wallpapers.loading && !root.wallpapers.error.length && root.library.count === 0
                    severity: "info"
                    icon: root.hasQuery ? "search_off" : "wallpaper"
                    title: root.hasQuery ? Strings.tr(root.i18n, "wallpaper.search.noResults") : Strings.tr(root.i18n, "wallpaper.search.noFilterMatch")
                    message: root.hasQuery ? Strings.tr(root.i18n, "wallpaper.search.noResultsHint") : ""
                }
            }
        }
    }
}
