import QtQuick
import LwpeGui.Theme

Text {
    id: root

    // ============================
    // Config
    // ============================

    required property string label
    readonly property real titleSpacing: 0.76

    // ============================
    // Main logic
    // ============================

    text: root.label.toUpperCase()
    color: Theme.textColor
    font.family: Theme.fontFamily
    font.pixelSize: 15
    font.weight: Font.ExtraBold
    font.letterSpacing: root.titleSpacing
}
