import QtQuick
import LwpeGui.Controls

Button {
    id: root

    // ============================
    // Config
    // ============================
    property string label: ""
    property string iconName: ""
    property int iconSize: 16
    property int paddingH: 6
    property int paddingV: 2
    property real labelPixelSize: 12

    // ============================
    // Main logic
    // ============================
    leftPadding: root.paddingH
    rightPadding: root.paddingH
    topPadding: root.paddingV
    bottomPadding: root.paddingV
    font.pixelSize: root.labelPixelSize
    implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding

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
