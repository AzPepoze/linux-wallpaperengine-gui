import QtQuick
import QtQuick.Effects
import LwpeGui.Theme

// The ring around a highlighted card, with a glow when glowRadius is set. Fades in and out.
Item {
    id: root

    // ============================
    // Config
    // ============================
    required property bool shown
    required property color ringColor
    required property int radius
    property color glowColor: "transparent"
    property int glowRadius: 0
    property int ringWidth: 3
    property int fadeDuration: 200

    // ============================
    // State
    // ============================
    // The last shown colors stay while the ring fades out.
    property color _ringColor: "transparent"
    property color _glowColor: "transparent"

    Binding {
        target: root
        property: "_ringColor"
        value: root.ringColor
        when: root.shown
        restoreMode: Binding.RestoreNone
    }

    Binding {
        target: root
        property: "_glowColor"
        value: root.glowColor
        when: root.shown
        restoreMode: Binding.RestoreNone
    }

    // ============================
    // Main logic
    // ============================
    anchors.fill: parent
    anchors.margins: -root.glowRadius
    opacity: root.shown ? 1 : 0
    visible: opacity > 0
    layer.enabled: root.visible && root.glowRadius > 0
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: root._glowColor
        shadowBlur: 1
        blurMax: root.glowRadius
        shadowOpacity: 1
    }

    Behavior on opacity { EasedAnimation { duration: Theme.duration(root.fadeDuration) } }
    Behavior on _ringColor {
        enabled: root.visible

        EasedColorAnimation { duration: Theme.duration(root.fadeDuration) }
    }
    Behavior on _glowColor {
        enabled: root.visible

        EasedColorAnimation { duration: Theme.duration(root.fadeDuration) }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: root.glowRadius
        radius: root.radius
        color: "transparent"
        border.width: root.ringWidth
        border.color: root._ringColor
    }
}
