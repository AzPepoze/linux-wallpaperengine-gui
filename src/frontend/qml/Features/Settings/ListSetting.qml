import QtQuick
import LwpeGui.Controls

SettingItem {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property string settingKey
    property string placeholder: ""
    property bool pathMode: false

    // ============================
    // Helpers
    // ============================

    signal openRequested(string path)

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    vertical: true
    controls: [
        ListEditor {
            width: parent.width
            pathMode: root.pathMode
            placeholder: root.placeholder
            items: root.settings.value(root.settingKey) ?? []
            onChanged: function (next) {
                root.settings.set(root.settingKey, next)
            }
            onOpenRequested: function (path) {
                root.openRequested(path)
            }
        }
    ]
}
