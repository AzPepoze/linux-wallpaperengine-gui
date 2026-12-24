import QtQuick
import QtQuick.Effects

// Cuts its content to rounded corners. Item.clip only cuts a plain rectangle.
Item {
    id: root

    // ============================
    // Config
    // ============================
    required property int radius
    default property alias content: frame.data

    // ============================
    // Main logic
    // ============================
    Item {
        id: frame

        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }

    Rectangle {
        id: mask

        anchors.fill: parent
        visible: false
        layer.enabled: true
        radius: root.radius
        color: "white"
    }
}
