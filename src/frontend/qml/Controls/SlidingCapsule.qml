pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import Wpe.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int capsulePadding: 4
    readonly property int borderWidth: 1
    readonly property int itemPaddingX: 14
    readonly property int itemPaddingY: 6
    readonly property real itemSize: 14
    readonly property int itemIconSize: 18
    readonly property int itemGap: 6
    readonly property int moveDuration: 250
    readonly property int shadowRadius: 0

    // ============================
    // Helpers
    // ============================
    function indexOfSelected() {
        for (let i = 0; i < root.options.length; ++i) {
            if (root.options[i].id === root.selectedId)
                return i
        }
        return -1
    }

    // ============================
    // State
    // ============================
    property var options: []
    property string selectedId: ""
    readonly property int selectedIndex: root.indexOfSelected()

    signal changed(string id)

    // ============================
    // Main logic
    // ============================
    implicitWidth: row.implicitWidth + root.capsulePadding * 2 + root.borderWidth * 2
    implicitHeight: row.implicitHeight + root.capsulePadding * 2 + root.borderWidth * 2
    radius: Theme.radiusFull
    color: Theme.bgSurface
    border.width: root.borderWidth
    border.color: Theme.borderColor

    Rectangle {
        id: indicator

        readonly property Item target: repeater.itemAt(root.selectedIndex)

        x: target ? row.x + target.x : 0
        y: target ? row.y + target.y : 0
        width: target ? target.width : 0
        height: target ? target.height : 0
        radius: Theme.radiusFull
        color: Theme.btnPrimaryBg
        opacity: target ? 1 : 0

        Behavior on x {
            NumberAnimation {
                duration: Theme.duration(root.moveDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Theme.duration(root.moveDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }
    }

    Row {
        id: row

        x: root.capsulePadding + root.borderWidth
        y: root.capsulePadding + root.borderWidth

        Repeater {
            id: repeater

            model: root.options

            T.AbstractButton {
                id: item

                required property var modelData

                readonly property bool active: root.selectedId === item.modelData.id
                readonly property color contentColor: item.active || item.hovered ? Theme.colorWhite : Theme.textColor

                padding: 0
                implicitWidth: content.implicitWidth + root.itemPaddingX * 2
                implicitHeight: content.implicitHeight + root.itemPaddingY * 2
                onClicked: root.changed(item.modelData.id)

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                Row {
                    id: content

                    anchors.centerIn: parent
                    spacing: root.itemGap

                    Icon {
                        visible: Boolean(item.modelData.icon)
                        name: item.modelData.icon ?? ""
                        size: root.itemIconSize
                        color: item.contentColor
                    }

                    Text {
                        visible: Boolean(item.modelData.label)
                        text: item.modelData.label ?? ""
                        color: item.contentColor
                        font.family: Theme.fontFamily
                        font.pixelSize: root.itemSize
                        font.weight: Font.Medium
                    }
                }
            }
        }
    }
}
