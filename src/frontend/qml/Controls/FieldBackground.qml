import QtQuick
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int focusRingWidth: 4

    // ============================
    // State
    // ============================
    property bool focused: false
    property bool hovered: false

    // ============================
    // Main logic
    // ============================
    radius: Theme.radiusLg
    color: root.focused ? Theme.bgSurfaceActive : (root.hovered ? Theme.bgSurfaceHover : Theme.bgSurface)
    Behavior on color {
        EasedColorAnimation { duration: Theme.duration(Theme.durationBase) }
    }
    border.width: 1
    border.color: root.focused ? Theme.btnPrimaryBg : (root.hovered ? Theme.borderColorHover : Theme.borderColor)
    Behavior on border.color {
        EasedColorAnimation { duration: Theme.duration(Theme.durationBase) }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -root.focusRingWidth
        radius: Theme.radiusLg + root.focusRingWidth
        color: "transparent"
        border.width: root.focusRingWidth
        border.color: Theme.focusRingLight
        opacity: root.focused ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            EasedAnimation { duration: Theme.duration(Theme.durationBase) }
        }
    }
}
