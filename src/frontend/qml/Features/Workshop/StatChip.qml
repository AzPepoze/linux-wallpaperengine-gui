import QtQuick
import QtQuick.Layouts
import LwpeGui.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property string iconName: ""
    property string label: ""
    readonly property int paddingX: 8
    readonly property int paddingY: 2
    readonly property int iconSize: 14
    readonly property int gap: 4
    readonly property int textSize: 14
    readonly property color chipBackground: Qt.rgba(1, 1, 1, 0.05)

    // ============================
    // Main logic
    // ============================
    implicitWidth: chipRow.implicitWidth + root.paddingX * 2
    implicitHeight: chipRow.implicitHeight + root.paddingY * 2
    radius: Theme.radiusFull
    color: root.chipBackground

    RowLayout {
        id: chipRow

        anchors.centerIn: parent
        spacing: root.gap

        Icon {
            name: root.iconName
            size: root.iconSize
            color: Theme.textMuted
        }

        Text {
            text: root.label
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.textSize
        }
    }
}
