import QtQuick
import LwpeGui.Theme

Button {
    id: root

    // ============================
    // Config
    // ============================
    property string iconName: ""
    property string label: ""
    readonly property int iconSize: 18

    // ============================
    // Main logic
    // ============================
    checkable: true
    variant: root.checked ? "primary" : "ghost"

    Icon {
        visible: root.iconName !== ""
        name: root.iconName
        size: root.iconSize
        color: root.labelColor
    }

    Text {
        visible: root.label !== ""
        text: root.label
        color: root.labelColor
        font: root.font
    }
}
