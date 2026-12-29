import QtQuick
import LwpeGui.Controls
import "EngineOptions.js" as EngineOptions

SettingItem {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property string settingKey
    required property var option
    property var options: []
    property string placeholder: ""

    // ============================
    // State
    // ============================

    property bool customPicked: false

    // ============================
    // Helpers
    // ============================

    function selectedValue() {
        if (root.customPicked)
            return EngineOptions.customValue
        return EngineOptions.selectedChoice(root.option, root.settings.value(root.settingKey))
    }

    function inputShown() {
        return root.selectedValue() === EngineOptions.customValue
    }

    function customText() {
        if (root.customPicked || !root.inputShown())
            return ""
        return String(root.settings.value(root.settingKey))
    }

    function choose(next) {
        if (next === EngineOptions.customValue) {
            root.customPicked = true
            return
        }
        root.customPicked = false
        root.settings.set(root.settingKey, next)
    }

    // Every stored change restarts the wallpaper, so the text is stored only when editing ends.
    function commit(text) {
        const next = text.trim()
        root.customPicked = false
        if (next === "") {
            field.text = root.customText()
            return
        }
        if (next !== root.customText())
            root.settings.setTyped(root.settingKey, next)
    }

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    controls: [
        Column {
            id: column

            width: Math.max(select.implicitWidth, field.implicitWidth)
            spacing: root.textGap * 2

            Select {
                id: select

                width: column.width
                options: root.options
                onChanged: function (next) {
                    root.choose(next)
                }
            }

            Input {
                id: field

                width: column.width
                visible: root.inputShown()
                placeholderText: root.placeholder
                onVisibleChanged: {
                    if (field.visible && root.customPicked)
                        field.forceActiveFocus()
                }
                onEditingFinished: root.commit(text)
            }
        }
    ]

    Binding {
        target: select
        property: "value"
        value: root.selectedValue()
    }

    Binding {
        target: field
        property: "text"
        value: root.customText()
        when: !field.activeFocus
    }
}
