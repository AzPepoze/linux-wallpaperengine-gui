import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

T.AbstractButton {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int buttonSize: Theme.toolbarControlHeight
    readonly property int cornerRadius: 10
    readonly property int iconSize: 20

    // ============================
    // Main logic
    // ============================
    checkable: true
    checked: true
    implicitWidth: root.buttonSize
    implicitHeight: root.buttonSize

    background: Rectangle {
        radius: root.cornerRadius
        color: root.checked
            ? (root.hovered ? Theme.btnPrimaryHoverBg : Theme.btnPrimaryBg)
            : (root.hovered ? Theme.bgSurfaceHover : "transparent")

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }
    }

    contentItem: Icon {
        name: "view_sidebar"
        size: root.iconSize
        color: root.checked ? Theme.colorWhite : Theme.textMuted

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}
