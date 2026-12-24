import QtQuick
import LwpeGui.Theme
import LwpeGui.Controls
import "SettingsSchema.js" as Schema

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var tr
    required property var desktop
    readonly property real docIconSize: 14

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 16

    InputSetting {
        settings: root.settings
        settingKey: Schema.keys.fps
        inputType: "number"
        label: root.tr("settings.general.fpsLimit")
        description: root.tr("settings.general.fpsLimitDesc")
    }

    SelectSetting {
        settings: root.settings
        settingKey: Schema.keys.scaling
        label: root.tr("settings.general.scalingMode")
        description: root.tr("settings.general.scalingModeDesc")
        options: Schema.localize(Schema.scalingOptions, root.tr)
    }

    SelectSetting {
        settings: root.settings
        settingKey: Schema.keys.clamping
        label: root.tr("settings.general.clampingMode")
        description: root.tr("settings.general.clampingModeDesc")
        options: Schema.localize(Schema.clampingOptions, root.tr)
    }

    SelectSetting {
        settings: root.settings
        settingKey: Schema.keys.layer
        label: root.tr("settings.general.layer")
        description: root.tr("settings.general.layerDesc")
        options: Schema.localize(Schema.layerOptions, root.tr)
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.noFullscreenPause
        label: root.tr("settings.general.noFullscreenPause")
        description: root.tr("settings.general.noFullscreenPauseDesc")
    }

    SlideReveal {
        shown: root.settings.value(Schema.keys.noFullscreenPause) !== true

        ToggleSetting {
            settings: root.settings
            settingKey: Schema.keys.fullscreenPauseOnlyActive
            label: root.tr("settings.general.fullscreenPauseOnlyActive")
            description: root.tr("settings.general.fullscreenPauseOnlyActiveDesc")
        }

        ListSetting {
            settings: root.settings
            settingKey: Schema.keys.fullscreenPauseIgnoreAppIds
            label: root.tr("settings.general.fullscreenPauseIgnoreAppIds")
            description: root.tr("settings.general.fullscreenPauseIgnoreAppIdsDesc")
            placeholder: root.tr("settings.general.fullscreenPauseIgnoreAppIdsPlaceholder")
        }
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.disableParticles
        label: root.tr("settings.general.disableParticles")
        description: root.tr("settings.general.disableParticlesDesc")
    }

    SelectSetting {
        settings: root.settings
        settingKey: Schema.keys.transition
        label: root.tr("settings.general.transitionEffect")
        description: root.tr("settings.general.transitionEffectDesc")
        options: Schema.localize(Schema.transitionOptions, root.tr)
    }

    InputSetting {
        settings: root.settings
        settingKey: Schema.keys.transitionDuration
        inputType: "number"
        label: root.tr("settings.general.transitionDuration")
        description: root.tr("settings.general.transitionDurationDesc")
    }

    SelectSetting {
        settings: root.settings
        settingKey: Schema.keys.transitionMode
        label: root.tr("settings.general.transitionMode")
        description: root.tr("settings.general.transitionModeDesc")
        options: Schema.localize(Schema.transitionModeOptions, root.tr)
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.customArgsEnabled
        label: root.tr("settings.advanced.enableCustomArgs")
    }

    SlideReveal {
        shown: root.settings.value(Schema.keys.customArgsEnabled) === true

        SettingItem {
            width: parent.width
            vertical: true
            label: root.tr("settings.advanced.customCommandArgs")
            description: root.tr("settings.advanced.customCommandArgsDesc")
            controls: [
                Column {
                    width: parent.width
                    spacing: 12

                    Input {
                        width: parent.width
                        text: root.settings.value(Schema.keys.customArgs) ?? ""
                        placeholderText: root.tr("settings.advanced.customArgsPlaceholder")
                        onTextEdited: root.settings.setTyped(Schema.keys.customArgs, text)
                    }

                    Button {
                        id: docButton

                        variant: "ghost"
                        onClicked: root.desktop.openUrl(Schema.commonOptionsUrl)

                        Icon {
                            name: "open_in_new"
                            size: root.docIconSize
                        }

                        Text {
                            text: root.tr("settings.advanced.commonOptionsDoc")
                            color: Theme.textColor
                            font.family: Theme.fontFamily
                            font.pixelSize: docButton.labelSize
                            font.weight: Font.DemiBold
                        }
                    }
                }
            ]
        }
    }
}
