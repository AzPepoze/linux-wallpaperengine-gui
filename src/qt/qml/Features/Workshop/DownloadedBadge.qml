import QtQuick
import Wpe.Controls
import Wpe.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property int iconSize: 14
    readonly property int padding: 3
    readonly property int borderWidth: 2
    readonly property color badgeColor: "#4caf50"

    // ============================
    // Main logic
    // ============================
    width: root.iconSize + root.padding * 2 + root.borderWidth * 2
    height: root.width
    radius: width / 2
    color: root.badgeColor
    border.width: root.borderWidth
    border.color: Theme.colorWhite

    Icon {
        anchors.centerIn: parent
        name: "check"
        size: root.iconSize
        color: Theme.colorWhite
    }
}
