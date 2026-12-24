import QtQuick
import LwpeGui.Controls

SettingItem {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property string settingKey

    // ============================
    // Helpers
    // ============================

    signal edited(bool checked)

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    controls: [
        Toggle {
            objectName: "settingControl"
            checked: root.settings.value(root.settingKey) === true
            onToggled: {
                root.settings.set(root.settingKey, checked)
                root.edited(checked)
            }
        }
    ]
}
