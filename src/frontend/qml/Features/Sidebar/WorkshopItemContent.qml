pragma ComponentBehavior: Bound

import QtQuick
import "../Wallpaper/Format.js" as Format
import "../Wallpaper/Strings.js" as Strings
import "SidebarFormat.js" as SidebarFormat
import LwpeGui.Controls
import LwpeGui.Theme

Column {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int sectionGap: 20
    readonly property int titleSize: 22
    readonly property real titleLineHeight: 1.3
    readonly property int titleBottomMargin: 8
    readonly property int creatorSize: 14
    readonly property int badgeSize: 13
    readonly property int badgePaddingX: 8
    readonly property int badgePaddingY: 2
    readonly property int badgeRadius: 12
    readonly property int tagGap: 6
    readonly property int infoGap: 8
    readonly property int tagRadius: 12
    readonly property int tagPaddingX: 10
    readonly property int tagPaddingY: 4
    readonly property int tagSize: 13
    readonly property int statMinWidth: 80
    readonly property int statGap: 10
    readonly property int statRadius: 6
    readonly property int statPadding: 12
    readonly property int statValueSize: 18
    readonly property int statLabelSize: 11
    readonly property real statLabelSpacing: 0.5
    readonly property int statHoverLift: 2
    readonly property int ruleHeight: 1
    readonly property string bannedColor: "#ff4d4d"

    // ============================
    // Inputs
    // ============================
    required property var wallpaper
    required property var tokens
    required property var i18n
    required property var markup
    property real fileSize: 0

    // ============================
    // State
    // ============================
    readonly property var projectData: root.wallpaper.projectData || ({})
    readonly property var stats: root.projectData.statistics || ({})
    readonly property string creator: root.projectData.creator || ""
    readonly property string title: root.projectData.title || root.wallpaper.id
    readonly property real displaySize: root.fileSize || (root.projectData.file_size ? parseInt(root.projectData.file_size) : root.projectData.fileSize || 0)
    readonly property string descriptionRaw: root.projectData.file_description || root.projectData.description || ""
    readonly property string descriptionMarkdown: root.markup ? root.markup.toMarkdown(root.descriptionRaw) : root.descriptionRaw
    readonly property var tags: root.projectData.tags || []
    readonly property var engagementStats: root.buildEngagement()
    readonly property var fileInfo: root.buildFileInfo()

    // ============================
    // Helpers
    // ============================
    function count(value, fallback) {
        return value !== undefined ? value : parseInt(fallback || "0")
    }

    function buildEngagement() {
        const data = root.projectData
        const stat = root.stats
        const views = count(data.views, stat.numUniqueWebsiteViews)
        const subs = data.subscriptions !== undefined ? data.subscriptions : count(data.Subs, stat.numSubscriptions)
        const favorites = count(data.favorited, stat.numFavorites)
        const upvotes = data.numUpvotes || 0
        return [
            {label: Strings.tr(root.i18n, "sidebar.workshop.views"), value: views},
            {label: Strings.tr(root.i18n, "sidebar.workshop.subs"), value: subs},
            {label: Strings.tr(root.i18n, "sidebar.workshop.favorites"), value: favorites},
            {label: Strings.tr(root.i18n, "sidebar.workshop.upvotes"), value: upvotes}
        ].filter(stat => stat.value > 0)
    }

    function buildFileInfo() {
        const data = root.projectData
        const created = SidebarFormat.timestampMs(data.time_created || data.timeCreated)
        const updated = SidebarFormat.timestampMs(data.time_updated || data.timeUpdated)
        const installed = SidebarFormat.timestampMs(root.wallpaper.installDate)
        const items = []
        if (root.displaySize > 0)
            items.push({label: Strings.tr(root.i18n, "sidebar.workshop.fileSize"), value: Format.bytes(root.displaySize) || Strings.tr(root.i18n, "ui.unknown"), banned: false})
        if (created > 0)
            items.push({label: Strings.tr(root.i18n, "sidebar.workshop.created"), value: SidebarFormat.dateOnly(created), banned: false})
        if (updated > 0)
            items.push({label: Strings.tr(root.i18n, "sidebar.workshop.updated"), value: SidebarFormat.dateOnly(updated), banned: false})
        if (installed > 0)
            items.push({label: Strings.tr(root.i18n, "sidebar.workshop.installed"), value: SidebarFormat.dateOnly(installed), banned: false})
        if (data.banned)
            items.push({label: Strings.tr(root.i18n, "sidebar.workshop.status"), value: Strings.tr(root.i18n, "sidebar.workshop.banned"), banned: true})
        return items
    }

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : 0
    spacing: root.sectionGap

    Column {
        width: root.width

        Text {
            width: parent.width
            text: root.title
            wrapMode: Text.Wrap
            lineHeight: root.titleLineHeight
            lineHeightMode: Text.ProportionalHeight
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.DemiBold
            color: root.tokens.text
        }

        Item {
            width: 1
            height: root.titleBottomMargin
        }

        Row {
            width: parent.width
            spacing: root.statGap

            Text {
                visible: root.creator !== ""
                text: Strings.tr(root.i18n, "workshop.browse.byCreator", { creator: root.creator })
                font.family: Theme.fontFamily
                font.pixelSize: root.creatorSize
                color: root.tokens.textMuted
            }

            Rectangle {
                visible: root.displaySize > 0
                anchors.verticalCenter: parent.verticalCenter
                radius: root.badgeRadius
                color: root.tokens.bgSurfaceActive
                border.width: 1
                border.color: root.tokens.btnPrimaryBg
                implicitWidth: badgeText.implicitWidth + root.badgePaddingX * 2
                implicitHeight: badgeText.implicitHeight + root.badgePaddingY * 2

                Text {
                    id: badgeText

                    anchors.centerIn: parent
                    text: Format.bytes(root.displaySize) || Strings.tr(root.i18n, "ui.unknown")
                    font.family: Theme.fontFamily
                    font.pixelSize: root.badgeSize
                    font.weight: Font.Bold
                    color: root.tokens.btnPrimaryBg
                }
            }
        }
    }

    SidebarSection {
        visible: root.tags.length > 0
        tokens: root.tokens
        title: Strings.tr(root.i18n, "sidebar.workshop.tags")

        Flow {
            width: parent.width
            spacing: root.tagGap

            Repeater {
                model: root.tags

                delegate: Rectangle {
                    id: chip

                    required property var modelData

                    radius: root.tagRadius
                    color: chipHover.hovered ? root.tokens.btnPrimaryBg : root.tokens.bgSurfaceHover

                    Behavior on color {
                        EasedColorAnimation { duration: Theme.durationBase }
                    }
                    border.width: 1
                    border.color: root.tokens.btnPrimaryBg
                    implicitWidth: chipText.implicitWidth + root.tagPaddingX * 2
                    implicitHeight: chipText.implicitHeight + root.tagPaddingY * 2

                    Text {
                        id: chipText

                        anchors.centerIn: parent
                        text: chip.modelData
                        font.family: Theme.fontFamily
                        font.pixelSize: root.tagSize
                        font.weight: Font.Medium
                        color: chipHover.hovered ? root.tokens.btnText : root.tokens.text

                        Behavior on color {
                            EasedColorAnimation { duration: Theme.durationBase }
                        }
                    }

                    HoverHandler {
                        id: chipHover
                    }
                }
            }
        }
    }

    SidebarSection {
        visible: root.descriptionMarkdown !== ""
        tokens: root.tokens
        title: Strings.tr(root.i18n, "sidebar.workshop.description")

        SidebarMarkdown {
            width: parent.width
            markdown: root.descriptionMarkdown
            tokens: root.tokens
        }
    }

    SidebarSection {
        visible: root.engagementStats.length > 0
        tokens: root.tokens
        title: Strings.tr(root.i18n, "sidebar.workshop.engagement")

        Grid {
            id: statsGrid

            readonly property int columnCount: Math.max(1, Math.floor((width + root.statGap) / (root.statMinWidth + root.statGap)))

            width: parent.width
            spacing: root.statGap
            columns: statsGrid.columnCount

            Repeater {
                model: root.engagementStats

                delegate: Rectangle {
                    id: card

                    required property var modelData

                    width: (statsGrid.width - statsGrid.spacing * (statsGrid.columns - 1)) / statsGrid.columns
                    height: cardColumn.implicitHeight + root.statPadding * 2
                    radius: root.statRadius
                    color: root.tokens.bgSurfaceHover
                    border.width: 1
                    border.color: cardHover.hovered ? root.tokens.btnPrimaryBg : root.tokens.borderColor

                    Behavior on border.color {
                        EasedColorAnimation { duration: Theme.durationBase }
                    }

                    transform: Translate {
                        y: cardHover.hovered ? -root.statHoverLift : 0

                        Behavior on y {
                            EasedAnimation { duration: Theme.durationBase }
                        }
                    }

                    Column {
                        id: cardColumn

                        anchors.centerIn: parent
                        width: parent.width - root.statPadding

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: Format.localeNumber(card.modelData.value)
                            font.family: Theme.fontFamily
                            font.pixelSize: root.statValueSize
                            font.weight: Font.Bold
                            color: root.tokens.text
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: card.modelData.label
                            font.family: Theme.fontFamily
                            font.pixelSize: root.statLabelSize
                            font.letterSpacing: root.statLabelSpacing
                            font.capitalization: Font.AllUppercase
                            color: root.tokens.textMuted
                        }
                    }

                    HoverHandler {
                        id: cardHover
                    }
                }
            }
        }
    }

    SidebarSection {
        visible: root.fileInfo.length > 0
        tokens: root.tokens
        title: Strings.tr(root.i18n, "sidebar.workshop.fileInfo")

        Column {
            width: parent.width
            spacing: root.infoGap

            Repeater {
                model: root.fileInfo

                delegate: SidebarInfoRow {
                    required property var modelData

                    width: parent.width
                    tokens: root.tokens
                    label: modelData.label + ":"
                    value: modelData.value
                    valueColor: modelData.banned ? root.bannedColor : root.tokens.text
                }
            }
        }
    }
}
