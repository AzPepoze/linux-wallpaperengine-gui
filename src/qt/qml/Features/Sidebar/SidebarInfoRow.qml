import QtQuick
import Wpe.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int paddingX: 12
    readonly property int paddingY: 8
    readonly property int accentWidth: 3
    readonly property real textSize: 14.4
    readonly property int radiusSize: 6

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

        anchors.left: parent.left
        anchors.leftMargin: root.accentWidth + root.paddingX
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        font.family: Theme.fontFamily
        font.pixelSize: root.textSize
        font.weight: Font.DemiBold
        color: root.tokens.text
    }

    Text {
        id: valueText

        anchors.right: parent.right
        anchors.rightMargin: root.paddingX
        anchors.verticalCenter: parent.verticalCenter
        text: root.value
        font.family: Theme.fontFamily
        font.pixelSize: root.textSize
        font.weight: Font.Medium
        color: root.valueColor
    }
}
