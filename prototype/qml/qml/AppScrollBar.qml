import QtQuick
import QtQuick.Controls.Basic

ScrollBar {
    id: bar

    property int thickness: 6
    property color thumbColor: "#007bff"
    property color thumbHoverColor: "#53a6ff"

    policy: ScrollBar.AsNeeded
    padding: 0
    minimumSize: 0.05

    background: Item {}

    contentItem: Rectangle {
        implicitWidth: bar.thickness
        implicitHeight: bar.thickness
        radius: bar.thickness / 2
        color: bar.hovered || bar.pressed ? bar.thumbHoverColor : bar.thumbColor
        opacity: bar.size < 1 ? 1 : 0
    }
}
