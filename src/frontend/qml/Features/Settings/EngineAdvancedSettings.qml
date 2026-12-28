import QtQuick
import LwpeGui.Theme
import LwpeGui.Controls
import "SettingsSchema.js" as Schema
import "EngineOptions.js" as EngineOptions

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var engineSettings
    required property var optionGroups
    required property var settingGroups
    required property var tr
    required property var desktop
    readonly property real docIconSize: 14

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 32

    EngineGroups {
        settings: root.settings
        engineSettings: root.engineSettings
        tr: root.tr
        groups: EngineOptions.pageGroups(root.optionGroups, root.settingGroups, "engineAdvanced")
    }

    Column {
        width: parent.width
        spacing: 16

        SettingsGroupHeading {
            label: EngineOptions.headingLabel("Custom", root.tr)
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
}
