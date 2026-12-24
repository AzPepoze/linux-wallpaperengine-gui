pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings

StatusState {
    id: root

    // ============================
    // Config
    // ============================
    readonly property var sources: [
        {
            url: "https://github.com/AzPepoze/linux-wallpaperengine",
            labelKey: "warnings.engine.azpepoze",
            descKey: "warnings.engine.azpepozeDesc"
        },
        {
            url: "https://github.com/Almamu/linux-wallpaperengine",
            labelKey: "warnings.engine.almamu",
            descKey: "warnings.engine.almamuDesc"
        }
    ]
    readonly property int labelSize: 14
    readonly property int sourceGap: 6
    readonly property int rowGap: 8
    readonly property int listGap: 16

    // ============================
    // Inputs
    // ============================
    required property var i18n
    property var desktop: null

    signal openSettingsRequested()

    // ============================
    // Helpers
    // ============================
    function openSource(url) {
        if (root.desktop !== null)
            root.desktop.openUrl(url)
    }

    // ============================
    // Main logic
    // ============================
    severity: "error"
    icon: "warning"
    title: Strings.tr(root.i18n, "warnings.engine.title")
    message: Strings.tr(root.i18n, "warnings.engine.desc")

    actions: Component {
        Column {
            id: actionsColumn

            width: root.maxMessageWidth
            spacing: root.listGap

            Repeater {
                model: root.sources

                delegate: Item {
                    id: entry

                    required property var modelData

                    width: actionsColumn.width
                    height: sourceButton.height + root.sourceGap + description.height

                    Button {
                        id: sourceButton

                        anchors.horizontalCenter: parent.horizontalCenter
                        variant: "primary"
                        onClicked: root.openSource(entry.modelData.url)

                        Text {
                            text: Strings.tr(root.i18n, entry.modelData.labelKey)
                            color: sourceButton.labelColor
                            font.family: Theme.fontFamily
                            font.pixelSize: root.labelSize
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        id: description

                        anchors.top: sourceButton.bottom
                        anchors.topMargin: root.sourceGap
                        width: entry.width
                        text: Strings.tr(root.i18n, entry.modelData.descKey)
                        color: Theme.textMuted
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        font.family: Theme.fontFamily
                        font.pixelSize: root.labelSize
                    }
                }
            }

            Item {
                width: actionsColumn.width
                height: haveItRow.height

                Row {
                    id: haveItRow

                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.rowGap

                    Text {
                        height: openSettingsButton.height
                        verticalAlignment: Text.AlignVCenter
                        text: Strings.tr(root.i18n, "warnings.engine.haveIt")
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: root.labelSize
                    }

                    Button {
                        id: openSettingsButton

                        variant: "ghost"
                        onClicked: root.openSettingsRequested()

                        Text {
                            text: Strings.tr(root.i18n, "warnings.engine.openSettings")
                            color: openSettingsButton.labelColor
                            font.family: Theme.fontFamily
                            font.pixelSize: root.labelSize
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }
}
