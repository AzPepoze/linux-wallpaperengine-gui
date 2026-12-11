import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int paddingX: 8
    readonly property int paddingY: 2
    readonly property int gap: 4
    readonly property int iconSize: 14
    readonly property int textSize: 14

    // ============================
    // Inputs
    // ============================
    property string iconName: ""
    property string label: ""
    property color textColor: Theme.textColor
    property color fillColor: Qt.rgba(1, 1, 1, 0.05)

    // ============================
    // Main logic
    // ============================
    implicitWidth: row.implicitWidth + 2 * root.paddingX
    implicitHeight: row.implicitHeight + 2 * root.paddingY
    radius: height / 2
    color: root.fillColor

    Row {
        id: row

        anchors.centerIn: parent
        spacing: root.gap

        Icon {
            name: root.iconName
            size: root.iconSize
            color: root.textColor
        }

        Text {
            text: root.label
            color: root.textColor
            font.family: Theme.fontFamily
            font.pixelSize: root.textSize
        }
    }
}
