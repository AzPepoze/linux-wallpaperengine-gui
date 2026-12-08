import QtQuick
import Wpe.Controls
import Wpe.Features.Wallpaper
import Wpe.Features.Sidebar
import Wpe.Layout
import "../Sidebar/SidebarTokens.js" as SidebarTokens

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int pagePadding: 20

    // ============================
    // Inputs
    // ============================
    required property var i18n
    required property var settings
    required property var wallpapers
    required property var library
    required property var screens
    required property var playlists
    property var previewState: null
    property var steam: null
    property var desktop: null
    property var tokens: null
    property var markup: null
    property var properties: null
    property var workshop: null

    signal previewToggleRequested(string folderId)

    // ============================
    // State
    // ============================
    property string viewMode: "grid"
    property string selectedFolder: ""
    readonly property string previewingId: root.previewState ? root.previewState.previewingId : ""
    readonly property bool steamRunning: root.steam ? root.steam.available : true
    readonly property var sidebarTokens: root.tokens ?? SidebarTokens.staticTokens()
    readonly property var sidebarMarkup: root.markup ?? fallbackMarkup
    readonly property var effectiveWorkshop: root.workshop ?? root.fallbackWorkshop
    readonly property var fallbackWorkshop: ({
        stateFor: function(fileId) {
            return {isSubscribed: false, isDownloaded: false, isDownloading: false, percent: 0};
        },
        subscribe: function(fileId) {},
        unsubscribe: function(fileId) {}
    })
    readonly property var selectedWallpaper: root.wallpaperFor(root.selectedFolder)

    onSelectedFolderChanged: root.revealOnPick(root.selectedFolder)

    // ============================
    // Helpers
    // ============================
    function revealOnPick(folder) {
        if (!folder || folder === SidebarState.lastPickedFolder)
            return;
        SidebarState.lastPickedFolder = folder;
        Navigation.sidebarHidden = false;
    }

    function wallpaperFor(id) {
        if (!id)
            return null;
        for (let i = 0; i < wallpaperRows.count; i++) {
            const row = wallpaperRows.itemAt(i);
            if (row.folderId === id) {
                return {
                    id: row.folderId,
                    isWorkshop: row.isWorkshop,
                    installDate: row.installDate,
                    folderPath: row.folderPath,
                    previewPath: row.preview,
                    projectData: {
                        title: row.title,
                        type: row.type,
                        contentrating: row.contentRating,
                        tags: row.tags || [],
                        approved: row.approved
                    }
                };
            }
        }
        return null;
    }

    // ============================
    // Main logic
    // ============================
    anchors.fill: parent
    anchors.margins: root.pagePadding

    SidebarMarkup {
        id: fallbackMarkup
    }

    Item {
        visible: false

        Repeater {
            id: wallpaperRows

            model: root.wallpapers

            delegate: Item {
                required property string folderId
                required property string title
                required property string preview
                required property var tags
                required property string type
                required property string contentRating
                required property bool approved
                required property bool isWorkshop
                required property var installDate
                required property string folderPath
            }
        }
    }

    Connections {
        target: root.screens

        function onApplied(id, target) {
            root.wallpapers.activeId = id;
            ToastManager.show("Applied \"" + root.wallpapers.titleFor(id) + "\" to " + target, "success");
        }

        function onErrorOccurred(message) {
            ToastManager.show(message, "error");
        }
    }

    Row {
        anchors.fill: parent
        spacing: 0

        WallpaperContainer {
            width: parent.width - sidebar.width
            height: parent.height
            i18n: root.i18n
            settings: root.settings
            library: root.library
            wallpapers: root.wallpapers
            viewMode: root.viewMode
            selectedFolder: root.selectedFolder
            sidebarOpen: !Navigation.sidebarHidden
            onSidebarToggled: (open) => Navigation.sidebarHidden = !open
            onViewModeRequested: (mode) => root.viewMode = mode
            onFolderSelected: (folder) => root.selectedFolder = folder
            onApplyRequested: (folder) => root.screens.apply(folder)
        }

        SidebarShell {
            id: sidebar

            height: parent.height
            hasContent: root.selectedWallpaper !== null
            previewSource: root.selectedWallpaper ? (root.selectedWallpaper.previewPath || "") : ""
            contentKey: root.selectedFolder
            onCloseRequested: root.selectedFolder = ""
            actions: [WorkshopActions {
                tokens: root.sidebarTokens
                i18n: root.i18n
                workshop: root.effectiveWorkshop
                wallpaperId: root.selectedFolder
                isWorkshop: root.selectedWallpaper !== null && root.selectedWallpaper.isWorkshop
                canSubscribe: false
                steamRunning: root.steamRunning
            }]
            content: [SidebarContent {
                wallpaper: root.selectedWallpaper
                tokens: root.sidebarTokens
                i18n: root.i18n
                markup: root.sidebarMarkup
                properties: root.properties
                fileSize: 0
                previewingId: root.previewingId
                onPreviewToggleRequested: (folderId) => root.previewToggleRequested(folderId)
                onOpenFolderRequested: (folderId) => {
                    if (root.desktop !== null && root.selectedWallpaper !== null && root.selectedWallpaper.folderPath)
                        root.desktop.openPath(root.selectedWallpaper.folderPath);
                }
            }]
            footer: [ApplyButton {
                tokens: root.sidebarTokens
                screens: root.screens
                i18n: root.i18n
                wallpaperId: root.selectedFolder
                isWorkshop: root.selectedWallpaper !== null && root.selectedWallpaper.isWorkshop
                workshop: root.effectiveWorkshop
            }]
        }
    }
}
