import QtQuick

Item {
    id: mask

    property real fadeTopPx: 20
    property real fadeBottomRatio: 0.03

    layer.enabled: true
    visible: false

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: mask.height > 0 ? mask.fadeTopPx / mask.height : 0; color: "white" }
            GradientStop { position: 1 - mask.fadeBottomRatio; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
