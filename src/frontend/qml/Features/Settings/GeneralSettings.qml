import QtQuick
import LwpeGui.Controls
import "SettingsSchema.js" as Schema

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var tr
    required property var i18n
    readonly property int uiTransparencyMin: 10
    readonly property int uiTransparencyMax: 100
    readonly property int uiTransparencyStep: 5
    readonly property real scrollSpeedMin: Schema.scrollSpeedRange.min
    readonly property real scrollSpeedMax: Schema.scrollSpeedRange.max
    readonly property real scrollSpeedStep: 0.1

    // ============================
    // Helpers
    // ============================

    signal actionRequested(string action, var payload)

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 16

    ConfirmRestart {
        id: restartPrompt

        settings: root.settings
        tr: root.tr
        messageKey: "playlist.messages.restartRequired"
        onConfirmed: root.actionRequested("restart", null)
    }

    SettingItem {
        width: parent.width
        label: root.tr("settings.general.language")
        description: root.tr("settings.general.languageDesc")
        controls: [
            Select {
                objectName: "languageSelect"
                value: root.i18n.language
                options: Schema.localize(Schema.languageOptions, root.tr)
                onChanged: function (next) {
                    root.i18n.language = next
                    root.settings.set(Schema.keys.language, next)
                }
            }
        ]
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.autostart
        label: root.tr("settings.general.autostart")
        description: root.tr("settings.general.autostartDesc")
        onEdited: checked => root.actionRequested("autostart", checked)
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.dynamicUiTheme
        label: root.tr("settings.general.dynamicTheme")
        description: root.tr("settings.general.dynamicThemeDesc")
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.dynamicSidebarTheme
        label: root.tr("settings.general.dynamicSidebarTheme")
        description: root.tr("settings.general.dynamicSidebarThemeDesc")
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.transparentUi
        label: root.tr("settings.general.transparentUi")
        description: root.tr("settings.general.transparentUiDesc")
        onEdited: restartPrompt.ask()
    }

    SlideReveal {
        shown: root.settings.value(Schema.keys.transparentUi) === true

        RangeSetting {
            settings: root.settings
            settingKey: Schema.keys.uiTransparency
            label: root.tr("settings.general.uiTransparency")
            description: root.tr("settings.general.uiTransparencyDesc")
            from: root.uiTransparencyMin
            to: root.uiTransparencyMax
            stepSize: root.uiTransparencyStep
        }
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.enableScrollMask
        label: root.tr("settings.general.scrollMask")
        description: root.tr("settings.general.scrollMaskDesc")
    }

    RangeSetting {
        settings: root.settings
        settingKey: Schema.keys.scrollSpeed
        label: root.tr("settings.general.scrollSpeed")
        description: root.tr("settings.general.scrollSpeedDesc")
        from: root.scrollSpeedMin
        to: root.scrollSpeedMax
        stepSize: root.scrollSpeedStep
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.doubleClickApply
        label: root.tr("settings.general.doubleClickApply")
        description: root.tr("settings.general.doubleClickApplyDesc")
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.hideTrayLabel
        label: root.tr("settings.general.hideTrayLabel")
        description: root.tr("settings.general.hideTrayLabelDesc")
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.enableGridWarpAnimation
        label: root.tr("settings.general.gridWarpAnimation")
        description: root.tr("settings.general.gridWarpAnimationDesc")
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.performanceMode
        label: root.tr("settings.general.performanceMode")
        description: root.tr("settings.general.performanceModeDesc")
    }
}
