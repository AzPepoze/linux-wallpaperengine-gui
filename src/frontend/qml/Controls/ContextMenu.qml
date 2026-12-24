pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

T.Popup {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int menuWidth: 220
    readonly property int menuPadding: 6
    readonly property int menuRadius: 8
    readonly property int edgeMargin: 10
    readonly property int submenuGap: 2
    readonly property int itemPaddingX: 10
    readonly property int itemPaddingY: 8
    readonly property int itemRadius: 6
    readonly property int itemGap: 10
    readonly property int iconSize: 16
    readonly property real itemSize: 14
    readonly property int dividerHeight: 1
    readonly property int dividerMargin: 4
    readonly property real disabledOpacity: 0.5
    readonly property int headerPaddingTop: 6
    readonly property int headerPaddingBottom: 4
    readonly property real headerSize: 12
    readonly property real headerSpacing: 0.5
    readonly property real dividerAlpha: 0.1
    readonly property int slideOffset: 5
    readonly property real openScale: 0.95
    readonly property int openDuration: Theme.durationSlow
    readonly property int closeDuration: Theme.durationBase
    readonly property int hoverDuration: 100
    readonly property int dangerFadeMs: 200
    readonly property int reopenGuardMs: 250

    // ============================
    // State
    // ============================
    property string title: ""
    property var items: []
    property int activeSubmenu: -1
    property double hiddenAt: 0

    // ============================
    // Helpers
    // ============================
    function show(x, y, menuItems, menuTitle) {
        // The right-click that closed the menu by pressing outside must not reopen it.
        if (Date.now() - root.hiddenAt < root.reopenGuardMs)
            return
        root.items = menuItems
        root.title = menuTitle ?? ""
        root.activeSubmenu = -1
        root.x = Math.max(0, Math.min(x, (T.Overlay.overlay ? T.Overlay.overlay.width : x) - root.menuWidth - root.edgeMargin))
        root.y = Math.max(0, Math.min(y, (T.Overlay.overlay ? T.Overlay.overlay.height : y) - menuBox.height - root.edgeMargin))
        root.open()
    }

    function hoverColor(hovered, danger) {
        if (!hovered)
            return "transparent"
        return danger ? Theme.errorBg : Theme.btnPrimaryBg
    }

    function contentColor(hovered, danger) {
        if (danger)
            return hovered ? Theme.colorWhite : Theme.errorColor
        return hovered ? Theme.btnPrimaryText : Theme.textColor
    }

    function activate(item) {
        if (item.disabled || item.divider || item.subMenu)
            return
        if (item.action)
            item.action()
        root.close()
    }

    // ============================
    // Main logic
    // ============================
    parent: T.Overlay.overlay
    padding: 0
    modal: false
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
    onAboutToHide: root.hiddenAt = Date.now()
    transformOrigin: Item.TopLeft

    enter: Transition {
        ParallelAnimation {
            EasedAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: Theme.duration(root.openDuration)
            }

            EasedAnimation {
                property: "scale"
                from: root.openScale
                to: 1
                duration: Theme.duration(root.openDuration)
            }

            EasedAnimation {
                property: "y"
                from: root.y - root.slideOffset
                to: root.y
                duration: Theme.duration(root.openDuration)
            }
        }
    }

    exit: Transition {
        ParallelAnimation {
            EasedAnimation {
                property: "opacity"
                from: 1
                to: 0
                duration: Theme.duration(root.closeDuration)
            }

            EasedAnimation {
                property: "scale"
                from: 1
                to: root.openScale
                duration: Theme.duration(root.closeDuration)
            }
        }
    }

    background: null

    contentItem: Item {
        width: menuBox.width
        height: menuBox.height

        Rectangle {
            id: menuBox

            width: root.menuWidth
            height: column.implicitHeight + root.menuPadding * 2
            radius: root.menuRadius
            color: Qt.alpha(Theme.bgOverlay, 1)
            border.width: 1
            border.color: Theme.borderColor

            Column {
                id: column

                x: root.menuPadding
                y: root.menuPadding
                width: menuBox.width - root.menuPadding * 2

                Item {
                    visible: root.title !== ""
                    width: parent.width
                    height: headerText.implicitHeight + root.headerPaddingTop + root.headerPaddingBottom

                    Text {
                        id: headerText

                        x: root.itemPaddingX
                        y: root.headerPaddingTop
                        width: parent.width - root.itemPaddingX * 2
                        text: root.title.toUpperCase()
                        elide: Text.ElideRight
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: root.headerSize
                        font.weight: Font.Bold
                        font.letterSpacing: root.headerSpacing
                    }
                }

                Repeater {
                    model: root.items

                    Item {
                        id: row

                        required property var modelData
                        required property int index

                        width: column.width
                        height: row.modelData.divider ? root.dividerHeight + root.dividerMargin * 2 : root.itemPaddingY * 2 + root.itemSize * 1.2
                        opacity: row.modelData.disabled ? root.disabledOpacity : 1

                        Behavior on opacity {
                            EasedAnimation { duration: Theme.durationBase }
                        }

                        Rectangle {
                            visible: Boolean(row.modelData.divider)
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: root.dividerHeight
                            color: Qt.alpha(Theme.colorWhite, root.dividerAlpha)
                        }

                        Rectangle {
                            id: itemBg

                            visible: !row.modelData.divider
                            width: parent.width
                            height: parent.height
                            radius: root.itemRadius
                            color: root.hoverColor(itemArea.containsMouse && !row.modelData.disabled, row.modelData.danger)

                            Behavior on color {
                                EasedColorAnimation {
                                    duration: Theme.duration(root.hoverDuration)
                                }
                            }
                        }

                        Row {
                            visible: !row.modelData.divider
                            x: root.itemPaddingX
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.itemGap

                            Icon {
                                visible: Boolean(row.modelData.icon)
                                name: row.modelData.icon ?? ""
                                size: root.iconSize
                                color: root.contentColor(itemArea.containsMouse, row.modelData.danger && !row.modelData.disabled)
                                anchors.verticalCenter: parent.verticalCenter

                                Behavior on color {
                                    EasedColorAnimation {
                                        duration: Theme.duration(row.modelData.danger ? root.dangerFadeMs : root.hoverDuration)
                                    }
                                }
                            }

                            Text {
                                text: row.modelData.label ?? ""
                                color: root.contentColor(itemArea.containsMouse, row.modelData.danger && !row.modelData.disabled)
                                font.family: Theme.fontFamily
                                font.pixelSize: root.itemSize
                                font.weight: Font.Medium
                                anchors.verticalCenter: parent.verticalCenter

                                Behavior on color {
                                    EasedColorAnimation {
                                        duration: Theme.duration(row.modelData.danger ? root.dangerFadeMs : root.hoverDuration)
                                    }
                                }
                            }
                        }

                        Icon {
                            visible: Boolean(row.modelData.subMenu)
                            name: "chevron_right"
                            size: root.iconSize
                            color: Theme.textColor
                            x: row.width - width - root.itemPaddingX
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        MouseArea {
                            id: itemArea

                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !row.modelData.divider
                            cursorShape: row.modelData.disabled ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                            onEntered: root.activeSubmenu = row.modelData.subMenu ? row.index : -1
                            onClicked: root.activate(row.modelData)
                        }

                        Rectangle {
                            id: submenu

                            enabled: root.activeSubmenu === row.index && Boolean(row.modelData.subMenu)
                            opacity: submenu.enabled ? 1 : 0
                            visible: opacity > 0
                            x: row.width + root.submenuGap
                            y: -root.menuPadding
                            width: root.menuWidth
                            height: subColumn.implicitHeight + root.menuPadding * 2
                            radius: root.menuRadius
                            color: Qt.alpha(Theme.bgOverlay, 1)
                            border.width: 1
                            border.color: Theme.borderColor

                            Behavior on opacity {
                                EasedAnimation { duration: Theme.durationBase }
                            }

                            Column {
                                id: subColumn

                                x: root.menuPadding
                                y: root.menuPadding
                                width: submenu.width - root.menuPadding * 2

                                Repeater {
                                    model: row.modelData.subMenu ?? []

                                    Item {
                                        id: subRow

                                        required property var modelData

                                        width: subColumn.width
                                    height: subRow.modelData.divider ? root.dividerHeight + root.dividerMargin * 2 : root.itemPaddingY * 2 + root.itemSize * 1.2

                                    Rectangle {
                                        visible: Boolean(subRow.modelData.divider)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: root.dividerHeight
                                        color: Qt.alpha(Theme.colorWhite, root.dividerAlpha)
                                    }

                                    Text {
                                        visible: !subRow.modelData.divider
                                        x: root.itemPaddingX
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: subRow.modelData.label ?? ""
                                        color: root.contentColor(subArea.containsMouse, subRow.modelData.danger && !subRow.modelData.disabled)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: root.itemSize
                                        font.weight: Font.Medium

                                        Behavior on color {
                                            EasedColorAnimation {
                                                duration: Theme.duration(subRow.modelData.danger ? root.dangerFadeMs : root.hoverDuration)
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: root.itemRadius
                                        visible: !subRow.modelData.divider
                                        color: root.hoverColor(subArea.containsMouse, subRow.modelData.danger)
                                        z: -1

                                        Behavior on color {
                                            EasedColorAnimation {
                                                duration: Theme.duration(root.hoverDuration)
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: subArea

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !subRow.modelData.divider
                                        onClicked: root.activate(subRow.modelData)
                                    }
                                }
                            }
                            }
                        }
                    }
                }
            }
        }
    }
}
