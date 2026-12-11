import QtQuick
import QtQuick.Effects
import LwpeGui.Theme

Image {
    id: root

    // ============================
    // Inputs
    // ============================
    property color tint: Theme.textColor
    property color glowColor: "transparent"

    // ============================
    // Main logic
    // ============================
    smooth: true
    layer.enabled: true
    layer.effect: MultiEffect {
        colorization: 1
        colorizationColor: root.tint
        shadowEnabled: root.glowColor.a > 0
        shadowColor: root.glowColor
        shadowBlur: 0.5
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
    }
}
