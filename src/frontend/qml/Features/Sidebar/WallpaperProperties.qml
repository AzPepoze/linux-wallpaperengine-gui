import QtQuick
import Wpe.Controls
import Wpe.Theme
import "../Wallpaper/Strings.js" as Strings

Column {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int resetAllGap: 4
    readonly property int statusPadding: 8
    readonly property int statusSize: 14
    readonly property int skeletonRows: 3
    readonly property int skeletonRowHeight: 36
    readonly property string resetAllLabel: "Reset all"

    // ============================
    // Inputs
    // ============================
    required property var properties
    required property string wallpaperId
    required property var tokens
    required property var i18n

    // ============================
    // State
    // ============================
    readonly property bool showStatus: root.properties !== null && (root.properties.loading || root.properties.count === 0)
    readonly property string statusText: root.properties !== null && root.properties.loading
        ? Strings.tr(root.i18n, "wallpaper.properties.loading")
        : Strings.tr(root.i18n, "wallpaper.properties.noConfigurable")

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : 0

    visible: root.properties !== null

    onWallpaperIdChanged: {
        if (root.wallpaperId !== "" && root.properties !== null)
            root.properties.load(root.wallpaperId)
    }

    Item {
        width: root.width
        visible: root.properties !== null && root.properties.hasSavedValues && !root.properties.loading
        height: visible ? resetAll.height + root.resetAllGap : 0

        SidebarPill {
            id: resetAll

            objectName: "reset-all"
            anchors.right: parent.right
            tokens: root.tokens
            glyph: "restart_alt"
            label: root.resetAllLabel
            muted: true
            paddingX: 10
            iconSize: 16
            onClicked: {
                if (root.properties !== null)
                    root.properties.resetAll()
            }
        }
    }

    Item {
        width: root.width
        visible: root.showStatus
        height: visible ? statusMessage.implicitHeight + root.statusPadding * 2 : 0

        Text {
            id: statusMessage

            y: root.statusPadding
            width: root.width
            text: root.statusText
            wrapMode: Text.Wrap
            font.family: Theme.fontFamily
            font.pixelSize: root.statusSize
            font.italic: true
            color: root.tokens.textMuted
        }
    }

    Column {
        width: parent.width
        spacing: root.statusPadding
        visible: root.properties !== null && root.properties.loading

        Repeater {
            model: root.skeletonRows

            LoadingSkeleton {
                objectName: "propertiesSkeleton"

                width: parent.width
                height: root.skeletonRowHeight
                radius: Theme.radiusSm
            }
        }
    }

    Repeater {
        model: root.properties

        delegate: WallpaperPropertyRow {
            visible: root.properties !== null && !root.properties.loading
            last: index === root.properties.count - 1
            wallpaperId: root.wallpaperId
            tokens: root.tokens
            properties: root.properties
        }
    }
}
