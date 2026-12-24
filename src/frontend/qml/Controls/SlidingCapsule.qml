pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import LwpeGui.Theme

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

    function refreshActiveItem() {
        root.activeItem = repeater.itemAt(root.selectedIndex)
    }

    // ============================
    // State
    // ============================
    property var options: []
    property string selectedId: ""
    readonly property int selectedIndex: root.indexOfSelected()
    property Item activeItem: null
    readonly property real itemsNaturalHeight: {
        let height = 0
        for (let i = 0; i < repeater.count; ++i) {
            const delegate = repeater.itemAt(i)
            if (delegate !== null)
                height = Math.max(height, delegate.implicitHeight)
        }
        return height
    }

    onSelectedIndexChanged: root.refreshActiveItem()

    signal changed(string id)

    // ============================
    // Main logic
    // ============================
    implicitWidth: row.implicitWidth + root.capsulePadding * 2 + root.borderWidth * 2
    implicitHeight: root.itemsNaturalHeight + root.capsulePadding * 2 + root.borderWidth * 2
    radius: Theme.radiusFull
    color: Theme.bgSurface
    border.width: root.borderWidth
    border.color: Theme.borderColor

    Rectangle {
        id: indicator

        objectName: "capsuleIndicator"
        x: root.activeItem ? row.x + root.activeItem.x : 0
        y: root.activeItem ? row.y + root.activeItem.y : 0
        width: root.activeItem ? root.activeItem.width : 0
        height: root.activeItem ? root.activeItem.height : 0
        radius: Theme.radiusFull
        color: Theme.btnPrimaryBg
        opacity: root.activeItem ? 1 : 0
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.shadowSm.color
            shadowVerticalOffset: Theme.shadowSm.offsetY
            shadowBlur: 0.5
        }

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

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: root.capsulePadding + root.borderWidth

        Repeater {
            id: repeater

            model: root.options
            onItemAdded: (index, item) => {
                if (index === root.selectedIndex)
                    root.activeItem = item
                Qt.callLater(root.refreshActiveItem)
            }
            onItemRemoved: Qt.callLater(root.refreshActiveItem)

            T.AbstractButton {
                id: item

                required property var modelData

                readonly property bool active: root.selectedId === item.modelData.id
                readonly property color contentColor: item.active || item.hovered ? Theme.colorWhite : Theme.textColor

                padding: 0
                height: row.height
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

                        Behavior on color {
                            EasedColorAnimation { duration: Theme.durationBase }
                        }
                    }

                    Text {
                        visible: Boolean(item.modelData.label)
                        text: item.modelData.label ?? ""
                        color: item.contentColor

                        Behavior on color {
                            EasedColorAnimation { duration: Theme.durationBase }
                        }

                        font.family: Theme.fontFamily
                        font.pixelSize: root.itemSize
                        font.weight: Font.Medium
                    }
                }
            }
        }
    }
}
