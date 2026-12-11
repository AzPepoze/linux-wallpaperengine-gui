import QtQuick
import LwpeGui.Theme
import LwpeGui.Controls

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property string title
    required property var items
    property string activeId: ""
    readonly property int titlePaddingX: 20
    readonly property int titlePaddingBottom: 8
    readonly property int titleBottomMargin: 4
    readonly property int titleSize: 15
    readonly property real titleSpacing: 0.76

    // ============================
    // Helpers
    // ============================

    signal selected(string id)

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 8

    Item {
        width: parent.width
        height: groupTitle.implicitHeight + root.titlePaddingBottom + 1 + root.titleBottomMargin

        Text {
            id: groupTitle

            x: root.titlePaddingX
            text: root.title.toUpperCase()
            color: Theme.textColor
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.ExtraBold
            font.letterSpacing: root.titleSpacing
        }

        Rectangle {
            y: groupTitle.implicitHeight + root.titlePaddingBottom
            width: parent.width
            height: 1
            color: Theme.borderColor
        }
    }

    Repeater {
        model: root.items

        SettingsNavItem {
            required property var modelData

            icon: modelData.icon
            label: modelData.label
            active: modelData.id === root.activeId
            onClicked: root.selected(modelData.id)
        }
    }
}
