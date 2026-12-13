pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    // ============================
    // Inputs
    // ============================
    required property var wallpaper
    required property var tokens
    required property var i18n
    required property var markup
    required property var properties
    property string previewingId: ""

    readonly property bool loading: loader.status === Loader.Loading

    signal openFolderRequested(string folderId)
    signal previewToggleRequested(string folderId)

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : 0
    height: loader.height

    Loader {
        id: loader

        width: root.width
        active: root.wallpaper !== null
        asynchronous: true
        sourceComponent: localContent
    }

    Component {
        id: localContent

        LocalWallpaperContent {
            wallpaper: root.wallpaper
            tokens: root.tokens
            i18n: root.i18n
            markup: root.markup
            properties: root.properties
            previewingId: root.previewingId
            onOpenFolderRequested: (folderId) => root.openFolderRequested(folderId)
            onPreviewToggleRequested: (folderId) => root.previewToggleRequested(folderId)
        }
    }
}
