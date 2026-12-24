import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property bool shown: true
    property real hiddenScale: 0.8

    // ============================
    // Main logic
    // ============================
    opacity: root.shown ? 1 : 0
    scale: root.shown ? 1 : root.hiddenScale
    visible: root.opacity > 0

    Behavior on opacity {
        EasedAnimation {
            duration: Theme.durationBase
        }
    }

    Behavior on scale {
        EasedAnimation {
            duration: Theme.durationBase
        }
    }
}
