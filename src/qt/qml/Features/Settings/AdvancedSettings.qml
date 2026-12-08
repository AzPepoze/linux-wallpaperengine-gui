import QtQuick
import QtQuick.Layouts
import Wpe.Theme
import Wpe.Controls
import "SettingsSchema.js" as Schema

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var tr
    required property var desktop
    readonly property var hookCells: [
        { header: true, key: "settings.advanced.hooks.variable" },
        { header: true, key: "settings.advanced.hooks.description" },
        { code: "$PREVIEW_PATH", key: "settings.advanced.hooks.previewPathDesc" },
        { code: "$VIDEO_PATH", key: "settings.advanced.hooks.videoPathDesc" },
        { code: "$IS_VIDEO", key: "settings.advanced.hooks.isVideoDesc" },
        { code: "$WALLPAPER_TITLE", key: "settings.advanced.hooks.wallpaperTitleDesc" },
        { code: "$WALLPAPER_TYPE", key: "settings.advanced.hooks.wallpaperTypeDesc" },
        { code: "$WALLPAPER_ID", key: "settings.advanced.hooks.wallpaperIdDesc" },
        { code: "$SCREEN_NAME", key: "settings.advanced.hooks.screenNameDesc" }
    ]
    readonly property real docIconSize: 14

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
        messageKey: "settings.advanced.restartConfirm"
        onConfirmed: root.actionRequested("restart", null)
    }

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.nativeWayland
        label: root.tr("settings.advanced.useNativeWayland")
        description: root.tr("settings.advanced.useNativeWaylandDesc")
        onEdited: restartPrompt.ask()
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
                        onEditingFinished: root.settings.set(Schema.keys.customArgs, text)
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

    ToggleSetting {
        settings: root.settings
        settingKey: Schema.keys.hookEnabled
        label: root.tr("settings.advanced.enableHooks")
        description: root.tr("settings.advanced.enableHooksDesc")
    }

    SlideReveal {
        shown: root.settings.value(Schema.keys.hookEnabled) === true

        SettingItem {
            width: parent.width
            vertical: true
            label: root.tr("settings.advanced.wallpaperChangeCommand")
            description: root.tr("settings.advanced.wallpaperChangeCommandDesc")
            controls: [
                Column {
                    width: parent.width
                    spacing: 12

                    HookVariableTable {
                        tr: root.tr
                        cells: root.hookCells
                    }

                    Input {
                        width: parent.width
                        text: root.settings.value(Schema.keys.wallpaperChangeCommand) ?? ""
                        placeholderText: root.tr("settings.advanced.hooks.commandPlaceholder")
                        onEditingFinished: root.settings.set(Schema.keys.wallpaperChangeCommand, text)
                    }
                }
            ]
        }
    }
}
