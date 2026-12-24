pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import LwpeGui.Theme
import "ColorUtils.js" as ColorUtils

Column {
    id: root

    // ============================
    // Config
    // ============================
    property var swatches: []
    readonly property int fieldPaddingLeft: 4
    readonly property int fieldPaddingRight: 12
    readonly property int fieldPaddingY: 4
    readonly property int fieldRadius: 10
    readonly property int swatchSize: 32
    readonly property int swatchRadius: 8
    readonly property int hexSize: 14
    readonly property int paletteMinWidth: 160
    readonly property int paletteMaxHeight: 120
    readonly property int paletteGap: 8
    readonly property int paletteInset: 10
    readonly property int paletteRadius: 10
    readonly property int chipSize: 28
    readonly property int chipRadius: 8
    readonly property int chipBorderWidth: 1
    readonly property int focusRingWidth: 3
    readonly property int hoverLift: 2
    readonly property int minWidth: 200

    // ============================
    // State
    // ============================
    property string value: "1 1 1"
    property string draft: ""
    readonly property string hexValue: ColorUtils.rgbFloatToHex(root.value)

    signal valueEdited(string value)

    // ============================
    // Helpers
    // ============================
    function commit(next) {
        root.value = next
        root.valueEdited(next)
    }

    function commitDraft() {
        const text = root.draft.trim()
        if (/^#?([0-9a-f]{3}|[0-9a-f]{6})$/i.test(text))
            root.commit(ColorUtils.hexToRgbFloat(text.startsWith("#") ? text : "#" + text))
        else if (/^\d*\.?\d+(\s+\d*\.?\d+){2}$/.test(text))
            root.commit(text)
        else
            root.draft = root.hexValue
    }

    function selectPalette(color) {
        root.commit(color.map(v => (v / 255).toFixed(3)).join(" "))
    }

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : implicitWidth

    onHexValueChanged: root.draft = root.hexValue

    ColorDialog {
        id: colorDialog

        selectedColor: ColorUtils.rgbFloatToQtColor(root.value)
        onAccepted: root.commit([selectedColor.r, selectedColor.g, selectedColor.b].map(v => v.toFixed(3)).join(" "))
    }

    Rectangle {
        id: field

        width: root.width
        height: Math.max(root.swatchSize, hexInput.implicitHeight) + root.fieldPaddingY * 2
        radius: root.fieldRadius
        color: Theme.bgSurfaceActive
        border.width: 1
        border.color: hexInput.activeFocus ? Theme.btnPrimaryBg : (hover.hovered ? Theme.borderColorHover : Theme.borderColor)

        Behavior on border.color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        HoverHandler {
            id: hover
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: root.fieldPaddingLeft
            spacing: root.paddingGap

            Rectangle {
                id: swatch

                width: root.swatchSize
                height: root.swatchSize
                radius: root.swatchRadius
                color: root.hexValue
                border.width: 1
                border.color: Theme.tintStrong
                anchors.verticalCenter: parent.verticalCenter

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: colorDialog.open()
                }
            }

            TextInput {
                id: hexInput

                width: field.width - swatch.width - root.fieldPaddingLeft - root.fieldPaddingRight - root.paddingGap
                anchors.verticalCenter: parent.verticalCenter
                text: root.draft
                color: Theme.textColor
                font.family: Theme.fontFamilyMono
                font.pixelSize: root.hexSize
                font.capitalization: Font.AllUppercase
                selectByMouse: true
                onTextEdited: root.draft = text
                onEditingFinished: root.commitDraft()
            }
        }
    }

    Rectangle {
        id: palettePanel

        visible: root.swatches.length > 0 && root.width >= root.paletteMinWidth
        width: root.width
        height: Math.min(paletteFlow.height + root.paletteInset * 2, root.paletteMaxHeight)
        radius: root.paletteRadius
        color: Theme.bgSurfaceActive
        border.width: 1
        border.color: Theme.borderColor
        clip: true

        Flickable {
            id: paletteScroller

            anchors.fill: parent
            anchors.margins: root.paletteInset
            contentHeight: paletteFlow.height
            boundsBehavior: Flickable.StopAtBounds

            Flow {
                id: paletteFlow

                width: parent.width
                spacing: root.paletteGap

                Repeater {
                    model: root.swatches

                    Rectangle {
                        id: chip

                        required property var modelData

                        width: root.chipSize
                        height: root.chipSize
                        radius: root.chipRadius
                        color: Qt.rgba(chip.modelData[0] / 255, chip.modelData[1] / 255, chip.modelData[2] / 255, 1)
                        border.width: root.chipBorderWidth
                        border.color: chipArea.containsMouse ? Theme.textColor : Theme.borderColor

                        Behavior on border.color {
                            EasedColorAnimation { duration: Theme.durationBase }
                        }

                        MouseArea {
                            id: chipArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectPalette(chip.modelData)
                        }
                    }
                }
            }
        }

        SmoothWheelScroll {
            flickable: paletteScroller
            passWhenStuck: true
        }
    }

    readonly property int paddingGap: 10
}
