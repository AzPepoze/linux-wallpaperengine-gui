import QtQuick
import Wpe.Theme
import Wpe.Controls

Rectangle {
    id: root

    // ============================
    // Config
    // ============================

    property string icon: ""
    property string label: ""
    property bool active: false
    readonly property int iconSize: 18
    readonly property int paddingY: 12
    readonly property int paddingX: 20
    readonly property int hoverShift: 4
    readonly property int gap: 14
    readonly property int fontSize: 15

    // ============================
    // Helpers
    // ============================

    signal clicked()

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    height: Math.max(root.iconSize, labelText.implicitHeight) + root.paddingY * 2
    radius: Theme.radiusLg
    color: root.active ? Theme.bgSurfaceActive : (hover.hovered ? Theme.bgSurfaceHover : "transparent")
    border.width: root.active ? 1 : 0
    border.color: Theme.borderColorHover

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.clicked()
    }

    Row {
        x: root.paddingX + (hover.hovered ? root.hoverShift : 0)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.gap

        Behavior on x {
            NumberAnimation {
                duration: Theme.durationBase
            }
        }

        Icon {
            name: root.icon
            size: root.iconSize
            color: root.active ? Theme.btnPrimaryBg : (hover.hovered ? Theme.textColor : Theme.textMuted)
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            id: labelText

            text: root.label
            color: root.active ? Theme.btnPrimaryBg : (hover.hovered ? Theme.textColor : Theme.textMuted)
            font.family: Theme.fontFamily
            font.pixelSize: root.fontSize
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
