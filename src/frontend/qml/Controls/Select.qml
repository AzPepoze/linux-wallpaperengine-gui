pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

T.ComboBox {
    id: root

    // ============================
    // Config
    // ============================
    readonly property real hoverAlpha: 0.08
    readonly property real selectedAlpha: 0.14
    property string placeholder: Strings.t("ui.selectOption")
    property real labelSize: 15
    readonly property real optionSize: 14
    readonly property int paddingX: 16
    readonly property int paddingY: 12
    readonly property int borderWidth: 1
    readonly property int focusRingWidth: 4
    readonly property int hoverLift: 1
    readonly property int chevronSize: 12
    readonly property int chevronMargin: 12
    readonly property int popupGap: 8
    readonly property int popupMaxHeight: 300
    readonly property int popupPadding: 8
    readonly property int optionPaddingX: 14
    readonly property int optionPaddingY: 12
    readonly property int optionGap: 12
    readonly property int checkSize: 14
    readonly property int slideOffset: 10
    readonly property int openDuration: 200
    readonly property int closeDuration: 150

    // ============================
    // Helpers
    // ============================
    function syncIndex() {
        root.currentIndex = root.indexOfValue(root.value)
    }

    function labelAt(index) {
        return index < 0 ? root.placeholder : root.model[index].label
    }

    function longestLabel() {
        return root.options.reduce((longest, option) => option.label.length > longest.length ? option.label : longest, root.placeholder)
    }

    function widestOptionLabel() {
        let widest = 0
        for (let i = 0; i < optionLabels.count; i++)
            widest = Math.max(widest, optionLabels.itemAt(i).implicitWidth)
        return widest
    }

    function optionColor(selected, hovered) {
        if (selected)
            return Qt.alpha(Theme.textColor, root.selectedAlpha)
        // Fade from the same colour at zero alpha so the tween never passes through black.
        return Qt.alpha(Theme.textColor, hovered ? root.hoverAlpha : 0)
    }

    // ============================
    // State
    // ============================
    property string value: ""
    property var options: []
    readonly property bool open: root.popup.visible

    signal changed(string value)

    // ============================
    // Main logic
    // ============================
    model: root.options
    textRole: "label"
    valueRole: "value"
    implicitWidth: labelMetrics.advanceWidth + root.paddingX * 2 + root.chevronSize + root.chevronMargin + root.borderWidth * 2
    implicitHeight: root.labelSize * 1.5 + root.paddingY * 2 + root.borderWidth * 2
    font.family: Theme.fontFamily
    font.pixelSize: root.labelSize
    font.weight: Font.Medium

    TextMetrics {
        id: labelMetrics

        font: root.font
        text: root.longestLabel()
    }

    Repeater {
        id: optionLabels

        model: root.options

        Text {
            required property var modelData

            visible: false
            text: modelData.label
            font.family: Theme.fontFamily
            font.pixelSize: root.optionSize
            font.weight: Font.Bold
        }
    }

    readonly property real optionRowWidth: root.widestOptionLabel() + root.optionPaddingX * 2 + root.optionGap + root.checkSize
    readonly property real overlayWidth: T.Overlay.overlay ? T.Overlay.overlay.width : root.width

    onValueChanged: root.syncIndex()
    onModelChanged: root.syncIndex()
    Component.onCompleted: root.syncIndex()

    onActivated: (index) => {
        root.value = root.model[index].value
        root.changed(root.value)
    }

    contentItem: Text {
        leftPadding: root.paddingX
        rightPadding: root.paddingX + root.chevronSize + root.chevronMargin
        text: root.labelAt(root.currentIndex)
        font: root.font
        color: Theme.textColor
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Icon {
        x: root.width - width - root.paddingX
        y: (root.height - height) / 2
        name: "expand_more"
        size: root.chevronSize
        color: root.open ? Theme.btnPrimaryBg : Theme.textMuted
        rotation: root.open ? 180 : 0
        visible: root.count > 0

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        Behavior on rotation {
            NumberAnimation {
                duration: Theme.durationSlow
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }
    }

    background: Rectangle {
        radius: Theme.radiusLg
        y: root.hovered && !root.open ? -root.hoverLift : 0
        color: root.open ? Theme.bgSurfaceActive : (root.hovered ? Theme.bgSurfaceHover : Theme.bgSurface)
        border.width: root.borderWidth
        border.color: root.open ? Theme.btnPrimaryBg : (root.hovered ? Theme.borderColorHover : Theme.borderColor)

        Behavior on y {
            EasedAnimation { duration: Theme.durationBase }
        }

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        Behavior on border.color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -root.focusRingWidth
            radius: Theme.radiusLg + root.focusRingWidth
            color: "transparent"
            border.width: root.focusRingWidth
            border.color: Theme.focusRingLight
            opacity: root.open ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationBase }
            }
        }
    }

    delegate: T.ItemDelegate {
        id: option

        required property var modelData
        required property int index

        width: root.popup.contentItem.width
        padding: 0
        highlighted: option.index === root.currentIndex

        contentItem: Text {
            leftPadding: root.optionPaddingX
            rightPadding: root.optionPaddingX + root.checkSize + root.optionGap
            text: option.modelData.label
            font.family: Theme.fontFamily
            font.pixelSize: root.optionSize
            font.weight: option.highlighted ? Font.Bold : Font.Medium
            color: Theme.textColor
            opacity: option.highlighted || option.hovered ? 1 : 0.9

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationBase }
            }
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            width: option.width
            height: option.height
            radius: Theme.radiusMd
            color: root.optionColor(option.highlighted, option.hovered)

            Behavior on color {
                EasedColorAnimation {
                    duration: Theme.durationBase
                }
            }

            Behavior on x {
                NumberAnimation {
                    duration: Theme.durationBase
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }
        }

        Icon {
            opacity: option.highlighted ? 1 : 0
            visible: opacity > 0
            name: "check"
            size: root.checkSize
            color: Theme.btnPrimaryBg
            anchors.right: parent.right
            anchors.rightMargin: root.optionPaddingX
            anchors.verticalCenter: parent.verticalCenter

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationBase }
            }
        }

        implicitHeight: root.optionSize * 1.5 + root.optionPaddingY * 2
    }

    popup: T.Popup {
        x: (root.width - width) / 2
        y: root.height + root.popupGap
        width: Math.max(root.width, Math.min(root.optionRowWidth + root.popupPadding * 2 + root.borderWidth * 2, root.overlayWidth))
        height: Math.min(list.contentHeight + root.popupPadding * 2, root.popupMaxHeight)
        padding: root.popupPadding
        closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

        enter: Transition {
            ParallelAnimation {
                EasedAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Theme.duration(root.openDuration)
                }
                NumberAnimation {
                    property: "y"
                    from: root.height + root.popupGap - root.slideOffset
                    to: root.height + root.popupGap
                    duration: Theme.duration(root.openDuration)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }
        }

        exit: Transition {
            EasedAnimation {
                property: "opacity"
                from: 1
                to: 0
                duration: Theme.duration(root.closeDuration)
            }
        }

        background: Rectangle {
            radius: Theme.radiusXl
            color: Qt.alpha(Theme.bgOverlay, 1)
            border.width: root.borderWidth
            border.color: Theme.borderColorHover
        }

        contentItem: ListView {
            id: list

            clip: true
            implicitHeight: contentHeight
            model: root.delegateModel
            currentIndex: root.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds

            SmoothWheelScroll {
                flickable: list
            }
        }
    }
}
