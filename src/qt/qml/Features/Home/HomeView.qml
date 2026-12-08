import QtQuick
import Wpe.Controls
import Wpe.Features.Wallpaper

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

    // ============================
    // State
    // ============================
    property string viewMode: "grid"
    property string selectedFolder: ""

    // ============================
    // Main logic
    // ============================
    anchors.fill: parent
    anchors.margins: root.pagePadding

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

    WallpaperContainer {
        anchors.fill: parent
        i18n: root.i18n
        settings: root.settings
        library: root.library
        wallpapers: root.wallpapers
        viewMode: root.viewMode
        selectedFolder: root.selectedFolder
        onViewModeRequested: (mode) => root.viewMode = mode
        onFolderSelected: (folder) => root.selectedFolder = folder
        onApplyRequested: (folder) => root.screens.apply(folder)
    }
}
