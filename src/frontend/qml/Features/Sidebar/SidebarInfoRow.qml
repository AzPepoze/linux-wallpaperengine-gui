import QtQuick
import QtQuick.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int paddingX: 12
    readonly property int paddingY: 8
    readonly property int accentWidth: 3
    readonly property int textSize: 14
    readonly property int radiusSize: 6
    readonly property int labelGap: 12

    // ============================
    // Inputs
    // ============================
    required property var tokens
    property string label: ""
    property string value: ""
    property color valueColor: root.tokens.text

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : 0
    height: Math.max(labelText.implicitHeight, valueText.implicitHeight) + root.paddingY * 2
    radius: root.radiusSize
    color: root.tokens.bgSurfaceHover

    Rectangle {
        width: root.accentWidth
        height: parent.height
        color: root.tokens.btnPrimaryBg
    }

    Text {
        id: labelText

        objectName: "info-label"

        anchors.left: parent.left
        anchors.leftMargin: root.accentWidth + root.paddingX
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        font.family: Theme.fontFamily
        font.pixelSize: root.textSize
        font.weight: Font.DemiBold
        color: root.tokens.text
        elide: Text.ElideNone
        maximumLineCount: 1
    }

    Text {
        id: valueText

        objectName: "info-value"

        anchors.left: labelText.right
        anchors.leftMargin: root.labelGap
        anchors.right: parent.right
        anchors.rightMargin: root.paddingX
        anchors.verticalCenter: parent.verticalCenter
        text: root.value
        font.family: Theme.fontFamily
        font.pixelSize: root.textSize
        font.weight: Font.Medium
        color: root.valueColor
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideMiddle
        maximumLineCount: 1
        wrapMode: Text.NoWrap

        HoverHandler {
            id: valueHover
        }

        ToolTip.visible: valueHover.hovered && valueText.truncated
        ToolTip.text: root.value
    }
}
