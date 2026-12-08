import QtQuick
import Wpe.Controls

SettingItem {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property string settingKey
    property real from: 0
    property real to: 100
    property real stepSize: 1

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    controls: [
        Range {
            from: root.from
            to: root.to
            stepSize: root.stepSize
            value: root.settings.value(root.settingKey) ?? root.from
            onValueChanged: {
                const stepped = root.stepSize > 0 ? Math.round(value / root.stepSize) * root.stepSize : value
                if (stepped !== root.settings.value(root.settingKey)) {
                    root.settings.set(root.settingKey, stepped)
                }
            }
        }
    ]
}
