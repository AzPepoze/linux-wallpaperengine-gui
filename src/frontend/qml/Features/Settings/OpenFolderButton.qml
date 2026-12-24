import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Button {
    id: root

    // ============================
    // Config
    // ============================

    required property var tr
    property int fixedHeight: 0
    readonly property int iconSize: 14
    readonly property int labelSize: 14

    // ============================
    // Helpers
    // ============================

    readonly property real edgePadding: root.fixedHeight > 0
        ? (root.fixedHeight - root.implicitContentHeight) / 2
        : root.paddingY

    // ============================
    // Main logic
    // ============================

    variant: "ghost"
    topPadding: root.edgePadding
    bottomPadding: root.edgePadding

    Item {
        width: icon.width + root.contentGap + label.implicitWidth
        height: label.implicitHeight

        Icon {
            id: icon

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            name: "folder_open"
            size: root.iconSize
            color: Theme.textColor
        }

        Text {
            id: label

            anchors.left: icon.right
            anchors.leftMargin: root.contentGap
            anchors.verticalCenter: parent.verticalCenter
            text: root.tr("settings.executable.openFolder")
            color: Theme.textColor
            font.family: Theme.fontFamily
            font.pixelSize: root.labelSize
            font.weight: Font.Medium
        }
    }
}
