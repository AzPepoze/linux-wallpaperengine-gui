import QtQuick

Item {
    id: fade

    property color fadeColor: "black"
    property real fadeTopPx: 20
    property real fadeBottomRatio: 0.03

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: fade.fadeTopPx
        gradient: Gradient {
            GradientStop { position: 0; color: fade.fadeColor }
            GradientStop { position: 1; color: Qt.alpha(fade.fadeColor, 0) }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Math.round(fade.height * fade.fadeBottomRatio)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(fade.fadeColor, 0) }
            GradientStop { position: 1; color: fade.fadeColor }
        }
    }
}
