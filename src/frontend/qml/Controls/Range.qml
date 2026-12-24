import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

Row {
    id: root

    // ============================
    // Config
    // ============================
    property alias value: slider.value
    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    readonly property int sliderDefaultWidth: 129
    readonly property int minWidth: 160
    readonly property int rangeWidth: Math.max(root.minWidth, root.sliderDefaultWidth + root.spacingX + root.boxWidth)
    readonly property int spacingX: 16
    readonly property int boxWidth: 64
    readonly property int boxHeight: 32
    readonly property int trackHeight: 6
    readonly property int trackHoverHeight: 8
    readonly property int thumbSize: 16
    readonly property real thumbHoverScale: 1.25
    readonly property real thumbPressScale: 1.4
    readonly property int ringWidth: 4
    readonly property int pressRingWidth: 6
    readonly property int boxBorderWidth: 1
    readonly property color thumbColor: Theme.colorWhite

    // ============================
    // Helpers
    // ============================
    function displayText() {
        return String(Math.round(slider.value * 100) / 100)
    }

    function commitText(text) {
        if (text.trim() === "")
            return
        const parsed = Number(text)
        if (!isNaN(parsed) && parsed !== slider.value)
            slider.value = parsed
    }

    // ============================
    // Main logic
    // ============================
    spacing: root.spacingX
    width: root.rangeWidth

    T.Slider {
        id: slider

        width: root.width - root.boxWidth - root.spacingX
        height: root.boxHeight
        implicitHeight: root.boxHeight
        from: 0
        to: 100
        stepSize: 1
        value: 0
        padding: 0

        background: Rectangle {
            x: slider.leftPadding
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: slider.availableWidth
            height: slider.hovered || slider.pressed ? root.trackHoverHeight : root.trackHeight
            radius: Theme.radiusFull
            color: Theme.rangeTrack

            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: Theme.radiusFull
                color: Theme.rangeFill
            }

            Behavior on height {
                NumberAnimation {
                    duration: Theme.durationBase
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }
        }

        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: root.thumbSize
            height: root.thumbSize
            radius: Theme.radiusFull
            color: root.thumbColor
            scale: slider.pressed ? root.thumbPressScale : (slider.hovered ? root.thumbHoverScale : 1)
            border.width: slider.pressed ? root.pressRingWidth : (slider.hovered ? root.ringWidth : 0)
            border.color: slider.pressed ? Theme.shadowPrimary : Theme.tintStrongest

            Behavior on border.width {
                EasedAnimation { duration: Theme.durationBase }
            }

            Behavior on border.color {
                EasedColorAnimation { duration: Theme.durationBase }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: Theme.duration(250)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.springCurve
                }
            }
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
    }

    Rectangle {
        id: box

        width: root.boxWidth
        height: root.boxHeight
        radius: Theme.radiusFull
        color: numberField.activeFocus ? Qt.alpha(Theme.primaryRawRgb, 0.08) : (boxHover.hovered ? Theme.tintSoft : Theme.tintFaint)
        border.width: root.boxBorderWidth
        border.color: numberField.activeFocus ? Theme.btnPrimaryBg : (boxHover.hovered ? Theme.tintStrong : Theme.tintSoft)

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        Behavior on border.color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        HoverHandler {
            id: boxHover
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: Theme.radiusFull + 2
            color: "transparent"
            border.width: 2
            border.color: Theme.focusRingLight
            opacity: numberField.activeFocus ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationBase }
            }
        }

        TextInput {
            id: numberField

            objectName: "rangeNumberInput"
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            color: Theme.textColor
            font.pixelSize: 14
            font.weight: Font.Bold
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            validator: DoubleValidator {
                bottom: slider.from
                top: slider.to
            }
            text: root.displayText()
            selectByMouse: true
            onTextEdited: root.commitText(text)
            onEditingFinished: {
                root.commitText(text)
                text = root.displayText()
            }
        }
    }
}
