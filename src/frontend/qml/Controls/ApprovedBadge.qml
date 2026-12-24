import QtQuick
import QtQuick.Effects
import LwpeGui.Theme

Icon {
    id: root

    // ============================
    // Config
    // ============================
    readonly property color glowColor: Qt.rgba(141 / 255, 255 / 255, 112 / 255, 0.8)

    // ============================
    // Main logic
    // ============================
    name: "emoji_events"
    size: 22
    color: Theme.textColor
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: root.glowColor
        shadowBlur: 0.6
        shadowOpacity: 1
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
    }
}
