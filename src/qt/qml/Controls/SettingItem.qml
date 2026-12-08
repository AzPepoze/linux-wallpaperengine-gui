import QtQuick
import Wpe.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property string label: ""
    property string description: ""
    property bool vertical: false
    property bool alignEnd: true
    readonly property int wideBreakpoint: 900
    readonly property int padding: 20
    readonly property int gap: 32
    readonly property int verticalGap: 16
    readonly property int labelSize: 17
    readonly property int descriptionSize: 14
    readonly property real labelSpacing: -0.2
    readonly property int textGap: 6
    readonly property real hoverBrightness: 1.2
    readonly property int borderWidth: 1

    // ============================
    // Helpers
    // ============================
    function fillColor() {
        return root.hovered ? Qt.lighter(Theme.bgSurface, root.hoverBrightness) : Theme.bgSurface
    }

    // ============================
    // Main logic
    // ============================
    property alias controls: controlRow.data
    readonly property bool wide: Window.width >= root.wideBreakpoint && !root.vertical

    readonly property bool hovered: hoverHandler.hovered

    implicitWidth: 400
    implicitHeight: flow.implicitHeight + root.padding * 2
    radius: Theme.radiusXl
    color: root.fillColor()
    border.width: root.borderWidth
    border.color: root.hovered ? Theme.borderColorHover : Theme.borderColor

    HoverHandler {
        id: hoverHandler
    }

    Flow {
        id: flow

        x: root.padding
        y: root.padding
        width: root.width - root.padding * 2
        spacing: root.wide ? 0 : root.verticalGap

        Column {
            id: info

            width: root.wide && root.alignEnd ? flow.width - controlRow.width - root.gap : flow.width
            spacing: root.textGap

            Text {
                visible: root.label !== ""
                text: root.label
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.labelSize
                font.weight: Font.Bold
                font.letterSpacing: root.labelSpacing
                wrapMode: Text.WordWrap
                width: parent.width
            }

            Text {
                visible: root.description !== ""
                text: root.description
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.descriptionSize
                wrapMode: Text.WordWrap
                lineHeight: 1.5
                lineHeightMode: Text.ProportionalHeight
                width: parent.width
            }
        }

        Row {
            id: controlRow

            spacing: root.textGap * 2
            width: root.vertical ? flow.width : implicitWidth
        }
    }
}
