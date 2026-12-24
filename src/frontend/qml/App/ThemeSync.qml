import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int percentScale: 100
    readonly property real resetChannel: 29 / 255

    // ============================
    // State
    // ============================
    property bool dynamicUiTheme: false
    property bool transparentUi: false
    property int uiTransparency: 80
    property string previewUrl: ""

    readonly property real uiAlpha: root.transparentUi ? root.uiTransparency / root.percentScale : 1
    readonly property color resetBackground: Qt.rgba(root.resetChannel, root.resetChannel, root.resetChannel, root.uiAlpha)

    // ============================
    // Helpers
    // ============================
    function reset() {
        Theme.resetOverrides()
        ThemeEngine.reset()
        Theme.bgApp = root.resetBackground
    }

    function apply() {
        if (root.dynamicUiTheme && root.previewUrl !== "")
            ThemeEngine.applyFromImage(root.previewUrl)
        else
            root.reset()
    }

    function previewChanged(item) {
        if (item.active && item.preview !== "")
            root.previewUrl = item.preview
        else if (!item.active && root.previewUrl === item.preview)
            root.previewUrl = ""
    }

    // ============================
    // Main logic
    // ============================
    Binding {
        target: ThemeEngine
        property: "alpha"
        value: root.uiAlpha
    }

    Connections {
        target: ThemeEngine

        function onColorsChanged(tokens) {
            Theme.applyOverrides(tokens)
        }
    }

    Instantiator {
        model: Wallpapers

        delegate: QtObject {
            id: entry

            required property bool active
            required property string preview

            onActiveChanged: root.previewChanged(entry)
            onPreviewChanged: root.previewChanged(entry)
            Component.onCompleted: root.previewChanged(entry)
        }
    }

    onDynamicUiThemeChanged: root.apply()
    onPreviewUrlChanged: root.apply()
    onUiAlphaChanged: {
        if (root.dynamicUiTheme && root.previewUrl !== "")
            return
        root.reset()
    }
    Component.onCompleted: root.apply()
}
