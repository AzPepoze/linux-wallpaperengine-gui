import QtQuick
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property string icon: ""
    property string tone: "default"
    readonly property int iconSize: 16
    readonly property int padding: 8
    readonly property int borderWidth: 1
    readonly property color idleText: Theme.textMuted
    readonly property color idleFill: Theme.tintFaint
    readonly property color hoverFill: Theme.tintMedium

    // ============================
    // Helpers
    // ============================
    function fillFor(hovered) {
        if (!hovered)
            return root.idleFill
        switch (root.tone) {
        case "danger": return Theme.errorBg
        case "success": return Theme.successBg
        default: return root.hoverFill
        }
    }

    function textFor(hovered) {
        if (!hovered)
            return root.idleText
        return root.tone === "default" ? Theme.textColor : Theme.colorWhite
    }

    // ============================
    // Main logic
    // ============================
    signal clicked()

    width: root.iconSize + root.padding * 2
    height: width
    radius: Theme.radiusMd
    color: root.fillFor(area.containsMouse)
    border.width: root.borderWidth
    border.color: Theme.borderColor

    Behavior on color {
        EasedColorAnimation { duration: Theme.durationBase }
    }

    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.textFor(area.containsMouse)

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
