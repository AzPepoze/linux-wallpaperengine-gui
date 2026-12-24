import QtQuick
import LwpeGui.Controls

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
    // Helpers
    // ============================

    function stepDecimals(step) {
        const text = String(step)
        const exponent = text.split("e")[1]
        if (exponent !== undefined)
            return Math.max(0, -Number(exponent))
        const dot = text.indexOf(".")
        return dot === -1 ? 0 : text.length - dot - 1
    }

    function snap(value) {
        if (root.stepSize <= 0)
            return value
        const stepped = Math.round(value / root.stepSize) * root.stepSize
        return Number(stepped.toFixed(root.stepDecimals(root.stepSize)))
    }

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    controls: [
        Range {
            objectName: "settingControl"
            from: root.from
            to: root.to
            stepSize: root.stepSize
            value: root.settings.value(root.settingKey) ?? root.from
            onValueChanged: {
                const stepped = root.snap(value)
                if (stepped !== root.settings.value(root.settingKey)) {
                    root.settings.set(root.settingKey, stepped)
                }
            }
        }
    ]
}
