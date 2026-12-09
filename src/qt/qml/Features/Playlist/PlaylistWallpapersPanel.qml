pragma ComponentBehavior: Bound

import QtQuick
import Wpe.Controls
import Wpe.Theme
import Wpe.Features.Display

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property string headerTitle: "Wallpapers"
    readonly property string noPlaylistText: "Select or create a playlist to manage wallpapers."
    readonly property string emptyPlaylistText: "No wallpapers in this playlist. Click on wallpapers below to add them."
    readonly property int headerPaddingBottom: 8
    readonly property int headerMarginBottom: 4
    readonly property int headerSize: 18
    readonly property int borderWidth: 1
    readonly property int stripPadding: 10
    readonly property int cardSpacing: 15
    readonly property int cardSize: 140
    readonly property real emptyLabelSize: 14
    readonly property int panelSpacing: 12

    // ============================
    // Inputs
    // ============================
    required property var playlists
    required property WallpaperIndex wallpaperIndex
    property bool hasActive: false
    property var items: []
    property string selectedFolder: ""

    // ============================
    // Signals
    // ============================
    signal itemActivated(string itemPath)
    signal removeRequested(int position)

    // ============================
    // Helpers
    // ============================
    function fileNameOf(path) {
        const parts = path.split(/[\/\\]/);
        return parts[parts.length - 1];
    }

    function entryOf(path) {
        const id = root.playlists.wallpaperIdFromItem(path);
        return id ? root.wallpaperIndex.entryFor(id) : null;
    }

    function titleOf(path) {
        const entry = root.entryOf(path);
        if (!entry) {
            return root.fileNameOf(path);
        }
        return entry.title || root.playlists.wallpaperIdFromItem(path);
    }

    function previewOf(path) {
        const entry = root.entryOf(path);
        return entry ? entry.preview : "";
    }

    function previewIsThumbOf(path) {
        const entry = root.entryOf(path);
        return entry ? !!entry.previewIsThumb : false;
    }

    function posterOf(path) {
        const entry = root.entryOf(path);
        return entry ? (entry.poster || "") : "";
    }

    function stripOf(path) {
        const entry = root.entryOf(path);
        return entry ? (entry.strip || "") : "";
    }

    function stripFrameWidthOf(path) {
        const entry = root.entryOf(path);
        return entry ? (entry.stripFrameWidth || 0) : 0;
    }

    function stripFrameHeightOf(path) {
        const entry = root.entryOf(path);
        return entry ? (entry.stripFrameHeight || 0) : 0;
    }

    function stripFrameCountOf(path) {
        const entry = root.entryOf(path);
        return entry ? (entry.stripFrameCount || 0) : 0;
    }

    function stripFrameDurationMsOf(path) {
        const entry = root.entryOf(path);
        return entry ? (entry.stripFrameDurationMs || 0) : 0;
    }

    function stripLoopCountOf(path) {
        const entry = root.entryOf(path);
        return entry ? (entry.stripLoopCount || 0) : 0;
    }

    function isSelected(path) {
        return root.selectedFolder !== "" && path.includes(root.selectedFolder);
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: column.implicitHeight

    Column {
        id: column

        width: parent.width
        spacing: root.panelSpacing

        Column {
            width: parent.width

            Text {
                width: parent.width
                text: root.hasActive ? root.headerTitle + " (" + root.items.length + ")" : root.headerTitle
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.headerSize
                font.weight: Font.DemiBold
            }

            Item {
                width: parent.width
                height: root.headerPaddingBottom
            }

            Rectangle {
                width: parent.width
                height: root.borderWidth
                color: Theme.borderColor
            }

            Item {
                width: parent.width
                height: root.headerMarginBottom
            }
        }

        Item {
            width: parent.width
            height: root.cardSize + 2 * root.stripPadding

            Text {
                anchors.centerIn: parent
                width: parent.width
                visible: !root.hasActive || root.items.length === 0
                text: root.hasActive ? root.emptyPlaylistText : root.noPlaylistText
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.emptyLabelSize
                font.italic: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            Flickable {
                id: strip

                anchors.fill: parent
                visible: root.hasActive && root.items.length > 0
                contentWidth: row.width + 2 * root.stripPadding
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: row

                    x: root.stripPadding
                    y: root.stripPadding
                    spacing: root.cardSpacing

                    Repeater {
                        model: root.items

                        PlaylistWallpaperCard {
                            id: card

                            required property string modelData
                            required property int index

                            title: root.titleOf(card.modelData)
                            preview: root.previewOf(card.modelData)
                            previewIsThumb: root.previewIsThumbOf(card.modelData)
                            poster: root.posterOf(card.modelData)
                            strip: root.stripOf(card.modelData)
                            stripFrameWidth: root.stripFrameWidthOf(card.modelData)
                            stripFrameHeight: root.stripFrameHeightOf(card.modelData)
                            stripFrameCount: root.stripFrameCountOf(card.modelData)
                            stripFrameDurationMs: root.stripFrameDurationMsOf(card.modelData)
                            stripLoopCount: root.stripLoopCountOf(card.modelData)
                            scrolling: strip.moving
                            selected: root.isSelected(card.modelData)
                            onActivated: root.itemActivated(card.modelData)
                            onRemoveRequested: root.removeRequested(card.index)
                        }
                    }
                }
            }

            SmoothWheelScroll {
                flickable: strip
                orientation: Qt.Horizontal
            }
        }
    }
}
