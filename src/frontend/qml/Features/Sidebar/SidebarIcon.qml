import QtQuick
import LwpeGui.Controls

Text {
    id: root

    // ============================
    // Config
    // ============================
    readonly property real defaultSize: 18

    // ============================
    // Inputs
    // ============================
    property string glyph: ""
    property real size: root.defaultSize
    property color iconColor: "white"

    // ============================
    // Main logic
    // ============================
    text: root.glyph
    font.family: IconFont.family
    font.pixelSize: root.size
    color: root.iconColor
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    width: root.size
    height: root.size
}
