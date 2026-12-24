import QtQuick
import LwpeGui.Controls

SettingItem {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property string settingKey
    property string inputType: "text"
    property string placeholder: ""

    // ============================
    // Helpers
    // ============================

    function storedText() {
        const stored = root.settings.value(root.settingKey)
        return stored === undefined || stored === null ? "" : String(stored)
    }

    function commit(text) {
        if (root.inputType !== "number") {
            if (text !== root.settings.value(root.settingKey))
                root.settings.setTyped(root.settingKey, text)
            return
        }
        const parsed = parseFloat(text)
        if (!isNaN(parsed) && parsed !== root.settings.value(root.settingKey)) {
            root.settings.setTyped(root.settingKey, parsed)
        }
    }

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    controls: [
        Input {
            type: root.inputType
            text: root.storedText()
            placeholderText: root.placeholder
            width: root.vertical ? parent.width : implicitWidth
            onTextEdited: root.commit(text)
            onEditingFinished: root.commit(text)
        }
    ]
}
