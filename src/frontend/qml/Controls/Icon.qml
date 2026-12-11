import QtQuick
import LwpeGui.Theme

Text {
    id: root

    // ============================
    // Config
    // ============================
    property string name: ""
    property real size: 24

    text: root.name
    font.family: IconFont.family
    font.pixelSize: root.size
    color: Theme.textColor
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    width: root.size
    height: root.size
}
