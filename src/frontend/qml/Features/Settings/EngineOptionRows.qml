import QtQuick
import "EngineOptions.js" as EngineOptions

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var tr
    property var rows: []

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 16

    Repeater {
        model: root.rows

        delegate: Loader {
            id: rowLoader

            required property var modelData
            readonly property var row: modelData
            readonly property var componentByControl: ({
                toggle: toggleControl,
                input: inputControl,
                select: selectControl,
                customSelect: customSelectControl,
                range: rangeControl,
                list: listControl
            })

            width: root.width
            sourceComponent: rowLoader.componentByControl[EngineOptions.controlFor(rowLoader.row)]

            Component {
                id: toggleControl

                ToggleSetting {
                    settings: root.settings
                    settingKey: rowLoader.row.longName
                    label: EngineOptions.labelFor(rowLoader.row, root.tr)
                    description: EngineOptions.descriptionFor(rowLoader.row, root.tr)
                }
            }

            Component {
                id: inputControl

                InputSetting {
                    settings: root.settings
                    settingKey: rowLoader.row.longName
                    inputType: rowLoader.row.option.kind === "string" ? "text" : "number"
                    label: EngineOptions.labelFor(rowLoader.row, root.tr)
                    description: EngineOptions.descriptionFor(rowLoader.row, root.tr)
                }
            }

            Component {
                id: selectControl

                SelectSetting {
                    settings: root.settings
                    settingKey: rowLoader.row.longName
                    label: EngineOptions.labelFor(rowLoader.row, root.tr)
                    description: EngineOptions.descriptionFor(rowLoader.row, root.tr)
                    options: EngineOptions.choicesFor(rowLoader.row.option, rowLoader.row.entry, root.tr)
                }
            }

            Component {
                id: customSelectControl

                CustomSelectSetting {
                    settings: root.settings
                    settingKey: rowLoader.row.longName
                    option: rowLoader.row.option
                    label: EngineOptions.labelFor(rowLoader.row, root.tr)
                    description: EngineOptions.descriptionFor(rowLoader.row, root.tr)
                    options: EngineOptions.customChoicesFor(rowLoader.row.option, rowLoader.row.entry, root.tr)
                    placeholder: EngineOptions.placeholderFor(rowLoader.row, root.tr)
                }
            }

            Component {
                id: rangeControl

                RangeSetting {
                    settings: root.settings
                    settingKey: rowLoader.row.longName
                    label: EngineOptions.labelFor(rowLoader.row, root.tr)
                    description: EngineOptions.descriptionFor(rowLoader.row, root.tr)
                }
            }

            Component {
                id: listControl

                ListSetting {
                    settings: root.settings
                    settingKey: rowLoader.row.longName
                    label: EngineOptions.labelFor(rowLoader.row, root.tr)
                    description: EngineOptions.descriptionFor(rowLoader.row, root.tr)
                    placeholder: EngineOptions.placeholderFor(rowLoader.row, root.tr)
                }
            }
        }
    }
}
