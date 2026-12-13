import QtQuick
import LwpeGui.Theme

Reveal {
    id: root

    // ============================
    // Config
    // ============================
    property string text: ""
    property real spinnerSize: Theme.spinnerSize
    property real thickness: Theme.spinnerThickness
    property int gap: 16
    property int textSize: 16

    // ============================
    // Main logic
    // ============================
    width: body.width
    height: body.height

    Column {
        id: body

        spacing: label.visible ? root.gap : 0

        Spinner {
            anchors.horizontalCenter: parent.horizontalCenter
            spinnerSize: root.spinnerSize
            thickness: root.thickness
        }

        Text {
            id: label

            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.text !== ""
            text: root.text
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.textSize
        }
    }
}
