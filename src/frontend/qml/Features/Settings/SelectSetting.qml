import QtQuick
import LwpeGui.Controls

SettingItem {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property string settingKey
    property var options: []

    // ============================
    // Helpers
    // ============================

    signal edited(string value)

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    controls: [
        Select {
            value: root.settings.value(root.settingKey) ?? ""
            options: root.options
            onChanged: function (next) {
                root.settings.set(root.settingKey, next)
                root.edited(next)
            }
        }
    ]
}
