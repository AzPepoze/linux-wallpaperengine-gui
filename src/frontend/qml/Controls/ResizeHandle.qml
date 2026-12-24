import QtQuick
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int thickness: 5
    readonly property int activeThickness: 7
    readonly property int edgeLineWidth: 2
    property real minWidth: 200
    property real maxWidth: 600
    property string position: "right"

    // ============================
    // State
    // ============================
    property real sidebarWidth: 280
    property bool resizing: false
    readonly property bool hovered: hoverHandler.hovered

    signal resized(real newWidth)

    // ============================
    // Helpers
    // ============================
    function clampWidth(pointerX) {
        return Math.max(root.minWidth, Math.min(root.maxWidth, pointerX))
    }

    // ============================
    // Main logic
    // ============================
    property var calculateWidth: root.clampWidth

    anchors.top: parent.top
    anchors.bottom: parent.bottom
    anchors.right: root.position === "right" ? parent.right : undefined
    anchors.left: root.position === "left" ? parent.left : undefined
    width: root.hovered || root.resizing ? root.activeThickness : root.thickness
    color: root.hovered || root.resizing ? Theme.btnPrimaryBg : "transparent"
    z: 10

    Behavior on width {
        EasedAnimation { duration: Theme.durationBase }
    }

    Behavior on color {
        EasedColorAnimation { duration: Theme.durationBase }
    }

    Rectangle {
        width: root.edgeLineWidth
        height: parent.height
        x: root.position === "right" ? 0 : parent.width - width
        color: Theme.borderColor
        opacity: root.hovered || root.resizing ? 0 : 1

        Behavior on opacity {
            EasedAnimation { duration: Theme.durationBase }
        }
    }

    HoverHandler {
        id: hoverHandler

        cursorShape: Qt.SplitHCursor
    }

    DragHandler {
        id: drag

        target: null
        yAxis.enabled: false
        cursorShape: Qt.SplitHCursor
        onActiveChanged: root.resizing = drag.active
        onCentroidChanged: {
            if (!drag.active)
                return
            root.sidebarWidth = root.calculateWidth(drag.centroid.scenePosition.x)
            root.resized(root.sidebarWidth)
        }
    }
}
