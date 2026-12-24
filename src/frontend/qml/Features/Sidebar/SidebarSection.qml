import QtQuick
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int framePadding: 16
    readonly property int frameRadius: 8
    readonly property int titleSize: 14
    readonly property int titlePaddingBottom: 4
    readonly property int titleBorderWidth: 2
    readonly property int titleMarginBottom: 12
    readonly property real titleLetterSpacing: 1
    readonly property int contentSpacing: 0

    // ============================
    // Inputs
    // ============================
    required property var tokens
    property string title: ""
    property bool framed: true
    default property alias content: body.data

    // ============================
    // Main logic
    // ============================
    readonly property int inset: root.framed ? root.framePadding : 0

    width: parent ? parent.width : 0
    height: body.height + root.inset * 2
    radius: root.frameRadius
    color: root.framed ? root.tokens.bgSurfaceActive : "transparent"

    Column {
        id: body

        x: root.inset
        y: root.inset
        width: root.width - root.inset * 2
        spacing: root.contentSpacing

        Column {
            id: titleBlock

            visible: root.title !== ""
            width: body.width

            Text {
                width: parent.width
                text: root.title
                font.family: Theme.fontFamily
                font.pixelSize: root.titleSize
                font.weight: Font.Bold
                font.capitalization: Font.AllUppercase
                font.letterSpacing: root.titleLetterSpacing
                color: root.tokens.textMuted
            }

            Item {
                width: 1
                height: root.titlePaddingBottom
            }

            Rectangle {
                width: parent.width
                height: root.titleBorderWidth
                color: root.tokens.btnPrimaryBg
            }

            Item {
                width: 1
                height: root.titleMarginBottom
            }
        }
    }
}
