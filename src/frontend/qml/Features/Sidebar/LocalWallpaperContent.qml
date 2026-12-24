import QtQuick
import LwpeGui.Theme
import "../Wallpaper/Format.js" as Format
import "../Wallpaper/Strings.js" as Strings
import "SidebarFormat.js" as SidebarFormat

Column {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int sectionGap: 20
    readonly property int titleSize: 22
    readonly property int titleBottomMargin: 8
    readonly property int pillGap: 8
    readonly property int infoGap: 8
    readonly property int ruleHeight: 1
    readonly property int pillSpacing: 6

    // ============================
    // Inputs
    // ============================
    required property var wallpaper
    required property var tokens
    required property var i18n
    required property var markup
    required property var properties
    property string previewingId: ""

    signal openFolderRequested(string folderId)
    signal previewToggleRequested(string folderId)

    // ============================
    // State
    // ============================
    readonly property string folderId: root.wallpaper.id
    readonly property var projectData: root.wallpaper.projectData || ({})
    readonly property string title: root.projectData.title || root.folderId
    readonly property bool previewing: root.previewingId === root.folderId
    readonly property real displaySize: root.wallpaper.folderSize || 0
    readonly property string description: root.projectData.description || ""
    readonly property string descriptionMarkdown: root.markup ? root.markup.toMarkdown(root.description) : root.description
    readonly property real installedMs: SidebarFormat.timestampMs(root.wallpaper.installDate)
    readonly property var tags: root.projectData.tags || []
    readonly property string workshopId: root.projectData.workshopid || ""
    readonly property bool approved: !!root.projectData.approved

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
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.DemiBold
            color: root.tokens.text
        }

        Item {
            width: 1
            height: root.titleBottomMargin
        }

        Flow {
            width: parent.width
            spacing: root.pillGap

            SidebarPill {
                tokens: root.tokens
                glyph: "folder_open"
                label: Strings.tr(root.i18n, "sidebar.local.folder") + " " + root.folderId
                onClicked: root.openFolderRequested(root.folderId)
            }

            SidebarPill {
                tokens: root.tokens
                glyph: root.previewing ? "stop" : "open_in_browser"
                label: root.previewing ? Strings.tr(root.i18n, "sidebar.local.stopPreview") : Strings.tr(root.i18n, "sidebar.local.livePreview")
                active: root.previewing
                iconSize: 14
                onClicked: root.previewToggleRequested(root.folderId)
            }
        }
    }

    SidebarSection {
        tokens: root.tokens
        title: Strings.tr(root.i18n, "sidebar.local.fileInfo")

        Column {
            width: parent.width
            spacing: root.infoGap

            SidebarInfoRow {
                objectName: "info-size"
                visible: root.displaySize > 0
                tokens: root.tokens
                label: Strings.tr(root.i18n, "sidebar.local.size")
                value: Format.bytes(root.displaySize) || Strings.tr(root.i18n, "ui.unknown")
            }

            SidebarInfoRow {
                objectName: "info-file"
                visible: !!root.projectData.file
                tokens: root.tokens
                label: Strings.tr(root.i18n, "sidebar.local.file")
                value: root.projectData.file || ""
            }

            SidebarInfoRow {
                objectName: "info-type"
                visible: !!root.projectData.type
                tokens: root.tokens
                label: Strings.tr(root.i18n, "sidebar.local.type")
                value: SidebarFormat.capitalize(root.projectData.type || "")
            }

            SidebarInfoRow {
                objectName: "info-version"
                visible: !!root.projectData.version
                tokens: root.tokens
                label: Strings.tr(root.i18n, "sidebar.local.version")
                value: String(root.projectData.version || "")
            }

            SidebarInfoRow {
                objectName: "info-rating"
                visible: !!root.projectData.contentrating
                tokens: root.tokens
                label: Strings.tr(root.i18n, "sidebar.local.rating")
                value: SidebarFormat.capitalize(root.projectData.contentrating || "")
            }

            SidebarInfoRow {
                objectName: "info-workshop-id"
                visible: root.workshopId !== ""
                tokens: root.tokens
                label: Strings.tr(root.i18n, "sidebar.local.workshopId")
                value: root.workshopId
            }

            SidebarInfoRow {
                objectName: "info-approved"
                visible: root.approved
                tokens: root.tokens
                label: Strings.tr(root.i18n, "sidebar.local.approved")
                value: Strings.tr(root.i18n, "sidebar.local.yes")
            }

            SidebarInfoRow {
                objectName: "info-installed"
                visible: root.installedMs > 0
                tokens: root.tokens
                label: Strings.tr(root.i18n, "sidebar.local.installed")
                value: root.installedMs > 0 ? SidebarFormat.dateTime(root.installedMs) : ""
            }
        }
    }

    SidebarSection {
        visible: root.tags.length > 0
        tokens: root.tokens
        title: Strings.tr(root.i18n, "sidebar.local.tags")

        Flow {
            width: parent.width
            spacing: root.pillSpacing

            Repeater {
                model: root.tags

                SidebarPill {
                    required property string modelData

                    objectName: "tag-" + modelData
                    tokens: root.tokens
                    label: modelData
                    muted: true
                }
            }
        }
    }

    SidebarSection {
        visible: root.description !== ""
        tokens: root.tokens
        title: Strings.tr(root.i18n, "sidebar.local.description")

        SidebarMarkdown {
            width: parent.width
            markdown: root.descriptionMarkdown
            tokens: root.tokens
        }
    }

    Rectangle {
        width: root.width
        height: root.ruleHeight
        color: root.tokens.borderColor
    }

    SidebarSection {
        visible: root.properties !== null
        framed: false
        tokens: root.tokens
        title: Strings.tr(root.i18n, "sidebar.local.properties")

        WallpaperProperties {
            properties: root.properties
            wallpaperId: root.folderId
            tokens: root.tokens
            i18n: root.i18n
        }
    }
}
