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
            titleKey: "warnings.engine.azpepoze",
            descKey: "warnings.engine.azpepozeDesc"
        },
        {
            url: "https://github.com/Almamu/linux-wallpaperengine",
            titleKey: "warnings.engine.almamu",
            descKey: "warnings.engine.almamuDesc"
        }
    ]
    readonly property int maxCardWidth: 560
    readonly property int cardPadding: 20
    readonly property int columnGap: 20
    readonly property int titleTextGap: 4
    readonly property int sourceTitleSize: 16
    readonly property int labelSize: 14
    readonly property int rowGap: 6
    readonly property int listGap: 20
    readonly property real cardWidth: Math.min(root.maxCardWidth, root.availableWidth - 2 * Theme.pageMargin)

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

            width: root.cardWidth
            spacing: root.listGap

            Rectangle {
                width: actionsColumn.width
                height: sourceList.height
                radius: Theme.radiusXl
                color: Theme.bgSurface
                border.width: 1
                border.color: Theme.borderColor

                Column {
                    id: sourceList

                    width: parent.width

                    Repeater {
                        model: root.sources

                        delegate: Item {
                            id: entry

                            required property var modelData
                            required property int index

                            width: sourceList.width
                            height: Math.max(entryText.height, sourceButton.height) + 2 * root.cardPadding

                            Rectangle {
                                visible: entry.index > 0
                                width: entry.width
                                height: 1
                                color: Theme.borderColor
                            }

                            Column {
                                id: entryText

                                anchors.left: parent.left
                                anchors.leftMargin: root.cardPadding
                                anchors.right: sourceButton.left
                                anchors.rightMargin: root.columnGap
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: root.titleTextGap

                                Text {
                                    width: parent.width
                                    text: Strings.tr(root.i18n, entry.modelData.titleKey)
                                    color: Theme.textColor
                                    wrapMode: Text.WordWrap
                                    font.family: Theme.fontFamily
                                    font.pixelSize: root.sourceTitleSize
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    width: parent.width
                                    text: Strings.tr(root.i18n, entry.modelData.descKey)
                                    color: Theme.textMuted
                                    wrapMode: Text.WordWrap
                                    font.family: Theme.fontFamily
                                    font.pixelSize: root.labelSize
                                }
                            }

                            Button {
                                id: sourceButton

                                anchors.right: parent.right
                                anchors.rightMargin: root.cardPadding
                                anchors.verticalCenter: parent.verticalCenter
                                variant: "primary"
                                text: Strings.tr(root.i18n, "warnings.engine.openGithub")
                                onClicked: root.openSource(entry.modelData.url)
                            }
                        }
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: root.rowGap

                Text {
                    text: Strings.tr(root.i18n, "warnings.engine.haveIt")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: root.labelSize
                }

                Text {
                    text: Strings.tr(root.i18n, "warnings.engine.openSettings")
                    color: Theme.link
                    font.family: Theme.fontFamily
                    font.pixelSize: root.labelSize
                    font.weight: Font.DemiBold
                    font.underline: settingsHover.hovered

                    HoverHandler {
                        id: settingsHover

                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        onTapped: root.openSettingsRequested()
                    }
                }
            }
        }
    }
}
