import QtQuick
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int paddingY: 4
    readonly property int gap: 6
    readonly property int textSize: 14
    readonly property int borderWidth: 1
    readonly property color activeText: "#ffffff"

    // ============================
    // Inputs
    // ============================
    required property var tokens
    property int paddingX: Theme.pillPaddingX
    property int iconSize: 14
    property string glyph: ""
    property string label: ""
    property bool active: false
    property bool muted: false

    signal clicked()

    // ============================
    // State
    // ============================
    readonly property color textColor: root.active ? root.activeText : (root.muted ? root.tokens.textMuted : root.tokens.text)

    // ============================
    // Main logic
    // ============================
    implicitWidth: content.implicitWidth + root.paddingX * 2
    implicitHeight: content.implicitHeight + root.paddingY * 2
    radius: height / 2
    color: root.active ? root.tokens.danger : (hover.hovered ? root.tokens.bgSurfaceHover : (root.muted ? "transparent" : root.tokens.bgSurface))
    border.width: root.borderWidth
    border.color: root.active ? root.tokens.danger : (hover.hovered ? root.tokens.borderColorHover : root.tokens.borderColor)

    Row {
        id: content

        anchors.centerIn: parent
        spacing: root.gap

        SidebarIcon {
            visible: root.glyph !== ""
            glyph: root.glyph
            size: root.iconSize
            iconColor: root.textColor
        }

        Text {
            objectName: "pill-label"
            text: root.label
            font.family: Theme.fontFamily
            font.pixelSize: root.textSize
            font.weight: Font.Medium
            color: root.textColor
        }
    }

    HoverHandler {
        id: hover

        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.clicked()
    }
}
