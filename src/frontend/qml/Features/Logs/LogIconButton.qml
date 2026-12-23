import QtQuick
import QtQuick.Controls
import LwpeGui.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property string icon: ""
    property string tooltip: ""
    property bool danger: false
    readonly property int buttonSize: 32
    readonly property int iconSize: 16
    readonly property int borderWidth: 1
    readonly property int buttonRadius: 10
    readonly property color idleFill: Qt.rgba(1, 1, 1, 0.04)
    readonly property color idleBorder: Qt.rgba(1, 1, 1, 0.06)
    readonly property color hoverFill: Qt.rgba(1, 1, 1, 0.1)
    readonly property color hoverBorder: Qt.rgba(1, 1, 1, 0.15)

    // ============================
    // Signals
    // ============================
    signal clicked()

    // ============================
    // Main logic
    // ============================
    width: root.buttonSize
    height: root.buttonSize
    radius: root.buttonRadius
    border.width: root.borderWidth
    color: !hover.hovered ? root.idleFill : (root.danger ? Theme.errorBgTranslucent : root.hoverFill)
    border.color: activeFocus ? Theme.btnPrimaryBg : (!hover.hovered ? root.idleBorder : (root.danger ? Qt.alpha(Theme.errorBg, 0.3) : root.hoverBorder))
    activeFocusOnTab: true
    ToolTip.visible: hover.hovered && root.tooltip !== ""
    ToolTip.text: root.tooltip

    Behavior on color {
        EasedColorAnimation {
            duration: Theme.duration(150)
        }
    }

    Behavior on border.color {
        EasedColorAnimation {
            duration: Theme.duration(150)
        }
    }

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.clicked()
    }

    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: !hover.hovered ? Theme.textMuted : (root.danger ? Theme.errorColor : Theme.textColor)

        Behavior on color {
            EasedColorAnimation {
                duration: Theme.duration(150)
            }
        }
    }
}
