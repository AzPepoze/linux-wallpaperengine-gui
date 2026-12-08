import QtQuick
import Wpe.Controls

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
            root.settings.set(root.settingKey, text)
            return
        }
        const parsed = parseInt(text, 10)
        if (!isNaN(parsed)) {
            root.settings.set(root.settingKey, parsed)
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
            onEditingFinished: root.commit(text)
        }
    ]
}
