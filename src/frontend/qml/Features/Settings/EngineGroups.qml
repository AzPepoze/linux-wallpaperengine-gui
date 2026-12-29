import QtQuick
import "SettingsSchema.js" as Schema
import "EngineOptions.js" as EngineOptions

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var engineSettings
    required property var tr
    property var groups: []
    readonly property string fullscreenAnchor: "--layer"

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 32

    Repeater {
        model: root.groups

        delegate: Column {
            id: group

            required property var modelData
            readonly property var headRows: EngineOptions.rowsThrough(group.modelData.rows, root.fullscreenAnchor)
            readonly property var tailRows: EngineOptions.rowsAfter(group.modelData.rows, root.fullscreenAnchor)
            readonly property bool hasFullscreen: group.modelData.hasFullscreen

            width: root.width
            spacing: 16

            SettingsGroupHeading {
                visible: group.modelData.heading !== ""
                label: EngineOptions.headingLabel(group.modelData.heading, root.tr)
            }

            EngineOptionRows {
                visible: group.headRows.length > 0
                settings: root.engineSettings
                tr: root.tr
                rows: group.headRows
            }

            ToggleSetting {
                visible: group.hasFullscreen
                settings: root.settings
                settingKey: Schema.keys.noFullscreenPause
                label: root.tr("settings.general.noFullscreenPause")
                description: root.tr("settings.general.noFullscreenPauseDesc")
            }

            SlideReveal {
                visible: group.hasFullscreen
                shown: root.settings.value(Schema.keys.noFullscreenPause) !== true

                EngineOptionRows {
                    settings: root.engineSettings
                    tr: root.tr
                    rows: group.modelData.fullscreenRows
                }
            }

            EngineOptionRows {
                visible: group.tailRows.length > 0
                settings: root.engineSettings
                tr: root.tr
                rows: group.tailRows
            }
        }
    }
}
