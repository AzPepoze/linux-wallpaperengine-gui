import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property int size: 14
    readonly property int borderWidth: 2
    readonly property int padding: 3
    readonly property color fillColor: "#4caf50"

    // ============================
    // Main logic
    // ============================
    width: iconItem.size + 2 * root.padding + 2 * root.borderWidth
    height: width
    radius: width / 2
    color: root.fillColor
    border.width: root.borderWidth
    border.color: Theme.colorWhite
    antialiasing: true

    Icon {
        id: iconItem

        anchors.centerIn: parent
        name: "check"
        size: root.size
        color: Theme.colorWhite
    }
}
