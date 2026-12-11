import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================

    readonly property int lineHeight: 1
    readonly property real lineOpacity: 0.5
    readonly property real fadeStart: 0.2
    readonly property real fadeEnd: 0.8

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    height: root.lineHeight
    opacity: root.lineOpacity

    Rectangle {
        anchors.centerIn: parent
        width: root.lineHeight
        height: root.width
        rotation: 90

        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Theme.borderColor, 0) }
            GradientStop { position: root.fadeStart; color: Theme.borderColor }
            GradientStop { position: root.fadeEnd; color: Theme.borderColor }
            GradientStop { position: 1; color: Qt.alpha(Theme.borderColor, 0) }
        }
    }
}
