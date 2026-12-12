import QtQuick
import LwpeGui.Controls
import LwpeGui.Features.Display
import LwpeGui.Features.Playlist
import LwpeGui.Features.Wallpaper
import LwpeGui.Features.Sidebar
import LwpeGui.Layout
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int pagePadding: 20
    readonly property int slideMs: 400
    readonly property int slideFadeMs: 200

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
    required property var themes
    required property var markup
    required property var properties
    property var workshop: null

    signal previewToggleRequested(string folderId)

    // ============================
    // State
    // ============================
    property string viewMode: "grid"
    property string selectedFolder: ""
    readonly property string previewingId: root.previewState ? root.previewState.previewingId : ""
    property bool steamRunning: true
    readonly property var sidebarTokens: {
        root.themes.revision
        return root.themes.tokensFor(root.displayedWallpaper ? (root.displayedWallpaper.previewPath || "") : "", root.settings.dynamicSidebarTheme)
    }
    readonly property var effectiveWorkshop: root.workshop ?? root.fallbackWorkshop
    readonly property var fallbackWorkshop: ({
        stateFor: function(fileId) {
            return {isSubscribed: false, isDownloaded: false, isDownloading: false, percent: 0};
        },
        subscribe: function(fileId) {},
        unsubscribe: function(fileId) {}
    })
    readonly property var selectedWallpaper: root.wallpaperFor(root.selectedFolder)
    readonly property var displayedWallpaper: root.wallpaperFor(sidebar.displayedContentKey)

    onSelectedFolderChanged: {
        if (root.selectedFolder)
            sidebarCloseTimer.stop();
        root.revealOnPick(root.selectedFolder);
        root.requestFolderSize(root.selectedFolder);
    }

    // ============================
    // Helpers
    // ============================
    function revealOnPick(folder) {
        if (!folder || folder === SidebarState.lastPickedFolder)
            return;
        SidebarState.lastPickedFolder = folder;
        Navigation.sidebarHidden = false;
    }

    function requestFolderSize(folder) {
        if (folder)
            root.wallpapers.loadFolderSize(folder);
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
                    thumbPath: row.previewIsThumb ? row.preview : "",
                    previewIsThumb: !!row.previewIsThumb,
                    poster: row.poster || "",
                    strip: row.strip || "",
                    stripFrameWidth: row.stripFrameWidth || 0,
                    stripFrameHeight: row.stripFrameHeight || 0,
                    stripFrameCount: row.stripFrameCount || 0,
                    stripFrameDurationMs: row.stripFrameDurationMs || 0,
                    stripLoopCount: row.stripLoopCount || 0,
                    folderSize: row.folderSize || 0,
                    projectData: {
                        title: row.title,
                        description: row.description || "",
                        file: row.file || "",
                        version: row.version || "",
                        workshopid: row.workshopId || "",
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

    Component.onCompleted: root.steamRunning = root.steam ? root.steam.available : true

    // Same duration as the sidebar width Behavior that animates it shut; the selection is cleared only when it fires.
    Timer {
        id: sidebarCloseTimer

        interval: Theme.durationSlow
        onTriggered: {
            if (Navigation.sidebarHidden)
                root.selectedFolder = "";
        }
    }

    Connections {
        target: Navigation

        function onSidebarHiddenChanged() {
            if (!Navigation.sidebarHidden)
                sidebarCloseTimer.stop();
        }
    }

    Connections {
        target: root.wallpapers

        function onCountChanged() {
            root.requestFolderSize(root.selectedFolder);
        }
    }

    Connections {
        target: root.steam

        function onAvailabilityChanged() {
            root.steamRunning = root.steam.available
        }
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
                required property bool previewIsThumb
                required property string poster
                required property string strip
                required property int stripFrameWidth
                required property int stripFrameHeight
                required property int stripFrameCount
                required property int stripFrameDurationMs
                required property int stripLoopCount
                required property string description
                required property string file
                required property string version
                required property string workshopId
                required property real folderSize
            }
        }
    }

    Connections {
        target: root.screens

        function onApplied(id, target) {
            root.wallpapers.activeId = id;
            const title = root.wallpapers.titleFor(id);
            ApplyToastManager.show(Strings.t("wallpaper.apply.applied", { title: title, target: target }), "success");
        }

        function onApplyFailed(id, target, error) {
            const title = root.wallpapers.titleFor(id);
            const message = target === ""
                ? Strings.t("wallpaper.apply.noDisplay", { title: title })
                : Strings.t("wallpaper.apply.applyFailed", { title: title, error: error });
            ApplyToastManager.show(message, "error");
        }

        function onErrorOccurred(message) {
            ToastManager.show(message, "error");
        }
    }

    Row {
        anchors.fill: parent
        spacing: 0

        Item {
            id: workspace

            width: parent.width - sidebar.width
            height: parent.height

            Column {
                width: parent.width
                height: parent.height

                Item {
                    id: displaySection

                    width: parent.width
                    height: Navigation.showDisplayManager ? displayColumn.implicitHeight : 0
                    clip: true
                    opacity: Navigation.showDisplayManager ? 1 : 0
                    visible: height > 0

                    Behavior on height {
                        EasedAnimation {
                            duration: Theme.duration(root.slideMs)
                        }
                    }

                    Behavior on opacity {
                        EasedAnimation {
                            duration: Theme.duration(root.slideFadeMs)
                        }
                    }

                    Column {
                        id: displayColumn

                        width: parent.width

                        DisplayBar {
                            width: parent.width
                            height: implicitHeight
                            i18n: root.i18n
                            screens: root.screens
                            wallpaperId: root.wallpapers.activeId || root.selectedFolder
                        }

                        DisplayManager {
                            width: parent.width
                            height: implicitHeight
                            i18n: root.i18n
                            screens: root.screens
                            wallpapers: root.wallpapers
                            activeId: root.wallpapers.activeId
                            onFolderSelected: (folder) => root.selectedFolder = folder
                        }
                    }
                }

                Item {
                    id: playlistSection

                    width: parent.width
                    height: Navigation.showPlaylistManager ? playlistManager.implicitHeight : 0
                    clip: true
                    opacity: Navigation.showPlaylistManager ? 1 : 0
                    visible: height > 0

                    Behavior on height {
                        EasedAnimation {
                            duration: Theme.duration(root.slideMs)
                        }
                    }

                    Behavior on opacity {
                        EasedAnimation {
                            duration: Theme.duration(root.slideFadeMs)
                        }
                    }

                    PlaylistManager {
                        id: playlistManager

                        width: parent.width
                        height: implicitHeight
                        i18n: root.i18n
                        playlists: root.playlists
                        settings: root.settings
                        screens: root.screens
                        wallpapers: root.wallpapers
                        selectedFolder: root.selectedFolder
                        shown: Navigation.showPlaylistManager
                        onWallpaperSelected: (folder) => root.selectedFolder = folder
                    }
                }

                WallpaperContainer {
                    width: parent.width
                    height: parent.height - displaySection.height - playlistSection.height
                    i18n: root.i18n
                    settings: root.settings
                    library: root.library
                    wallpapers: root.wallpapers
                    playlists: root.playlists
                    steam: root.steam
                    desktop: root.desktop
                    viewMode: root.viewMode
                    selectedFolder: root.selectedFolder
                    sidebarOpen: !Navigation.sidebarHidden
                    onSidebarToggled: (open) => Navigation.sidebarHidden = !open
                    onViewModeRequested: (mode) => root.viewMode = mode
                    onFolderSelected: (folder) => root.selectedFolder = folder
                    onApplyRequested: (folder) => root.screens.apply(folder)
                    onPlaylistAddRequested: (folder) => playlistManager.addWallpaper(folder)
                }
            }
        }

        SidebarShell {
            id: sidebar

            height: parent.height
            hasContent: root.selectedWallpaper !== null
            previewSource: root.displayedWallpaper ? (root.displayedWallpaper.thumbPath || root.displayedWallpaper.previewPath || "") : ""
            posterSource: root.displayedWallpaper ? (root.displayedWallpaper.poster || root.displayedWallpaper.thumbPath || root.displayedWallpaper.previewPath || "") : ""
            stripSource: root.displayedWallpaper ? (root.displayedWallpaper.strip || "") : ""
            stripFrameWidth: root.displayedWallpaper ? (root.displayedWallpaper.stripFrameWidth || 0) : 0
            stripFrameHeight: root.displayedWallpaper ? (root.displayedWallpaper.stripFrameHeight || 0) : 0
            stripFrameCount: root.displayedWallpaper ? (root.displayedWallpaper.stripFrameCount || 0) : 0
            stripFrameDurationMs: root.displayedWallpaper ? (root.displayedWallpaper.stripFrameDurationMs || 0) : 0
            stripLoopCount: root.displayedWallpaper ? (root.displayedWallpaper.stripLoopCount || 0) : 0
            previewAnimated: root.displayedWallpaper ? (!!root.displayedWallpaper.strip || !!root.displayedWallpaper.thumbPath) : false
            contentKey: root.selectedFolder
            tokens: root.sidebarTokens
            onCloseRequested: {
                Navigation.sidebarHidden = true;
                sidebarCloseTimer.restart();
            }
            actions: [WorkshopActions {
                tokens: root.sidebarTokens
                i18n: root.i18n
                workshop: root.effectiveWorkshop
                wallpaperId: sidebar.displayedContentKey
                isWorkshop: root.displayedWallpaper !== null && root.displayedWallpaper.isWorkshop
                canSubscribe: false
                steamRunning: root.steamRunning
            }]
            content: [SidebarContent {
                wallpaper: root.displayedWallpaper
                tokens: root.sidebarTokens
                i18n: root.i18n
                markup: root.markup
                properties: root.properties
                previewingId: root.previewingId
                onPreviewToggleRequested: (folderId) => root.previewToggleRequested(folderId)
                onOpenFolderRequested: (folderId) => {
                    if (root.desktop !== null && root.displayedWallpaper !== null && root.displayedWallpaper.folderPath)
                        root.desktop.openPath(root.displayedWallpaper.folderPath);
                }
            }]
            footer: [ApplyButton {
                tokens: root.sidebarTokens
                screens: root.screens
                i18n: root.i18n
                wallpaperId: sidebar.displayedContentKey
                isWorkshop: false
                workshop: root.effectiveWorkshop
            }]
        }
    }
}
