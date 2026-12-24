pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import LwpeGui.Controls
import LwpeGui.Theme

Column {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int headerTopMargin: 12
    readonly property int headerBottomMargin: 4
    readonly property int rowPadding: 12
    readonly property int notePaddingTop: 8
    readonly property int notePaddingBottom: 12
    readonly property int inlineGap: 16
    readonly property int stackedColumnGap: 8
    readonly property int stackedRowGap: 10
    readonly property int controlWidth: 180
    readonly property int controlHeight: 32
    readonly property int resetSize: 28
    readonly property int resetRadius: 8
    readonly property int resetIconSize: 16
    readonly property int borderHeight: 1
    readonly property int labelSize: 15

    // ============================
    // Inputs
    // ============================
    required property string name
    required property string type
    required property string header
    required property string label
    required property string note
    required property bool showRow
    required property bool stacked
    required property string value
    required property bool hasSaved
    required property real min
    required property real max
    required property real step
    required property var options
    required property bool last
    required property string wallpaperId
    required property var tokens
    required property var properties

    // ============================
    // State
    // ============================
    readonly property bool isNote: root.type === "group" || root.type === "text"
    readonly property bool isSlider: root.type === "slider"
    readonly property bool isToggle: root.type === "boolean"
    readonly property bool isSelect: root.type === "combolist"
    readonly property bool isColor: root.type === "color"
    readonly property bool isTextInput: !root.isSlider && !root.isToggle && !root.isSelect && !root.isColor
    readonly property bool ownLine: root.stacked || root.isTextInput
    readonly property bool checked: root.value === "1" || root.value === "true"
    readonly property bool hasHeader: !root.isNote && root.header !== ""
    readonly property bool hasRow: !root.isNote && root.showRow
    readonly property bool hasBorder: root.hasRow && !root.last
    readonly property real slotHeight: {
        if (root.isColor)
            return picker.height
        if (root.isSelect)
            return Math.max(root.controlHeight, select.implicitHeight)
        if (root.isTextInput)
            return input.implicitHeight
        return root.controlHeight
    }

    // ============================
    // Helpers
    // ============================
    function numberValue() {
        const parsed = parseFloat(root.value)
        return Number.isNaN(parsed) ? root.min : parsed
    }

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : 0

    Item {
        width: root.width
        visible: root.hasHeader
        height: visible ? headerText.implicitHeight + root.headerTopMargin + root.headerBottomMargin : 0

        SidebarMarkdown {
            id: headerText

            y: root.headerTopMargin
            width: root.width
            markdown: root.header
            tokens: root.tokens
        }
    }

    Item {
        width: root.width
        visible: root.isNote
        height: visible ? noteText.implicitHeight + root.notePaddingTop + root.notePaddingBottom : 0

        SidebarMarkdown {
            id: noteText

            y: root.notePaddingTop
            width: root.width
            markdown: root.note
            tokens: root.tokens
            pixelSize: root.labelSize
        }
    }

    Item {
        id: rowBox

        width: root.width
        visible: root.hasRow
        height: visible ? grid.implicitHeight + root.rowPadding * 2 : 0

        GridLayout {
            id: grid

            y: root.rowPadding
            width: rowBox.width
            columns: root.ownLine ? 2 : 3
            columnSpacing: root.ownLine ? root.stackedColumnGap : root.inlineGap
            rowSpacing: root.stackedRowGap

            SidebarMarkdown {
                id: labelText

                Layout.row: 0
                Layout.column: 0
                Layout.columnSpan: root.ownLine ? 2 : 1
                Layout.fillWidth: true
                markdown: root.label
                tokens: root.tokens
                pixelSize: root.labelSize
            }

            Item {
                id: slot

                Layout.row: root.ownLine ? 1 : 0
                Layout.column: root.ownLine ? 0 : 1
                Layout.fillWidth: root.ownLine
                implicitWidth: root.isToggle ? toggle.implicitWidth : root.controlWidth
                implicitHeight: root.slotHeight

                Range {
                    id: slider

                    objectName: "slider-" + root.name
                    visible: root.isSlider
                    width: slot.width
                    from: root.min
                    to: root.max
                    stepSize: root.step
                    onValueChanged: {
                        if (slider.visible && slider.value !== root.numberValue())
                            root.properties.setValue(root.name, String(slider.value))
                    }
                }

                Binding {
                    target: slider
                    property: "value"
                    value: root.numberValue()
                    when: slider.visible
                }

                Toggle {
                    id: toggle

                    objectName: "toggle-" + root.name
                    visible: root.isToggle
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    onToggled: {
                        if (toggle.checked !== root.checked)
                            root.properties.setValue(root.name, toggle.checked ? "1" : "0")
                    }
                }

                Binding {
                    target: toggle
                    property: "checked"
                    value: root.checked
                    when: toggle.visible
                }

                Select {
                    id: select

                    visible: root.isSelect
                    width: slot.width
                    options: root.options
                    onChanged: (selected) => {
                        if (selected !== root.value)
                            root.properties.setValue(root.name, selected)
                    }
                }

                Binding {
                    target: select
                    property: "value"
                    value: root.value
                    when: select.visible
                }

                ColorPicker {
                    id: picker

                    objectName: "color-" + root.name
                    visible: root.isColor
                    width: slot.width
                    swatches: root.tokens.palette
                    onValueEdited: (edited) => {
                        if (edited !== root.value)
                            root.properties.setValue(root.name, edited)
                    }
                }

                Binding {
                    target: picker
                    property: "value"
                    value: root.value
                    when: picker.visible
                }

                TextArea {
                    id: input

                    visible: root.isTextInput
                    width: slot.width
                    onEditingFinished: {
                        if (input.text !== root.value)
                            root.properties.setValue(root.name, input.text)
                    }
                }

                Binding {
                    target: input
                    property: "text"
                    value: root.value
                    when: input.visible
                }
            }

            Item {
                id: resetSlot

                objectName: "reset-" + root.name

                Layout.row: root.ownLine ? 1 : 0
                Layout.column: root.ownLine ? 1 : 2
                implicitWidth: root.resetSize
                implicitHeight: root.resetSize
                opacity: root.hasSaved ? 1 : 0
                enabled: root.hasSaved

                Rectangle {
                    anchors.fill: parent
                    radius: root.resetRadius
                    color: resetHover.hovered ? root.tokens.bgSurfaceHover : "transparent"

                    Behavior on color {
                        EasedColorAnimation { duration: Theme.durationBase }
                    }
                }

                SidebarIcon {
                    anchors.centerIn: parent
                    glyph: "restart_alt"
                    size: root.resetIconSize
                    iconColor: resetHover.hovered ? root.tokens.text : root.tokens.textMuted

                    Behavior on iconColor {
                        EasedColorAnimation { duration: Theme.durationBase }
                    }
                }

                HoverHandler {
                    id: resetHover

                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: root.properties.resetValue(root.name)
                }
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: root.borderHeight
            visible: root.hasBorder
            color: root.tokens.borderColor
        }
    }
}
