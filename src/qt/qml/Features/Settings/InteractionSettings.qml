import QtQuick
import "SettingsSchema.js" as Schema

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var tr

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 16

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.disableMouse
        label: root.tr("settings.interaction.disableMouse")
        description: root.tr("settings.interaction.disableMouseDesc")
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.disableParallax
        label: root.tr("settings.interaction.disableParallax")
        description: root.tr("settings.interaction.disableParallaxDesc")
    }
}
