import QtQuick
import "SettingsSchema.js" as Schema

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var tr
    readonly property int volumeMax: 100

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 16

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.silence
        label: root.tr("settings.audio.silenceWallpaper")
        description: root.tr("settings.audio.silenceWallpaperDesc")
    }

    SlideReveal {
        shown: root.settings.value(Schema.keys.silence) !== true

        RangeSetting {
            settings: root.settings
            settingKey: Schema.keys.volume
            label: root.tr("settings.audio.volume")
            description: root.tr("settings.audio.volumeDesc")
            from: 0
            to: root.volumeMax
        }

        ToggleSetting {
            settings: root.settings
            settingKey: Schema.keys.noAutomute
            label: root.tr("settings.audio.noAutomute")
            description: root.tr("settings.audio.noAutomuteDesc")
        }

        ToggleSetting {
            settings: root.settings
            settingKey: Schema.keys.noAudioProcessing
            label: root.tr("settings.audio.noAudioProcessing")
            description: root.tr("settings.audio.noAudioProcessingDesc")
        }
    }
}
