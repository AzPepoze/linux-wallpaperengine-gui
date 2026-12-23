pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme
import LwpeGui.Features.Display

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property string headerTitle: "Wallpapers"
    readonly property string noPlaylistTitle: "No playlist selected"
    readonly property string noPlaylistText: "Select or create a playlist to manage wallpapers."
    readonly property string emptyPlaylistTitle: "No wallpapers in this playlist"
    readonly property string emptyPlaylistText: "Click on wallpapers below to add them."
    readonly property int headerPaddingBottom: 8
    readonly property int headerMarginBottom: 4
    readonly property int headerSize: 18
    readonly property int borderWidth: 1
    readonly property int stripPadding: 10
    readonly property int cardSpacing: 15
    readonly property int cardSize: 140
    readonly property int panelSpacing: 12
    readonly property int moveDuration: 250
    readonly property real enterScale: 0.8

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

    // Updates the list entry by entry, so only the changed cards animate.
    function syncEntries() {
        for (let i = entries.count - 1; i >= 0; i--) {
            if (root.items.indexOf(entries.get(i).path) < 0)
                entries.remove(i);
        }
        for (let i = 0; i < root.items.length; i++) {
            const from = root.entryPosition(root.items[i], i);
            if (from < 0)
                entries.insert(i, { path: root.items[i] });
            else if (from !== i)
                entries.move(from, i, 1);
        }
        if (entries.count > root.items.length)
            entries.remove(root.items.length, entries.count - root.items.length);
    }

    function entryPosition(path, start) {
        for (let i = start; i < entries.count; i++) {
            if (entries.get(i).path === path)
                return i;
        }
        return -1;
    }

    function isSelected(path) {
        return root.selectedFolder !== "" && path.includes(root.selectedFolder);
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: column.implicitHeight
    onItemsChanged: root.syncEntries()
    Component.onCompleted: root.syncEntries()

    ListModel {
        id: entries
    }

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

            StatusState {
                anchors.centerIn: parent
                visible: !root.hasActive || root.items.length === 0
                severity: "info"
                icon: "queue_music"
                title: root.hasActive ? root.emptyPlaylistTitle : root.noPlaylistTitle
                message: root.hasActive ? root.emptyPlaylistText : root.noPlaylistText
            }

            ListView {
                id: strip

                anchors.fill: parent
                orientation: ListView.Horizontal
                leftMargin: root.stripPadding
                rightMargin: root.stripPadding
                spacing: root.cardSpacing
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: entries

                add: Transition {
                    EasedAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.duration(root.moveDuration) }
                    EasedAnimation { property: "scale"; from: root.enterScale; to: 1; duration: Theme.duration(root.moveDuration) }
                }
                remove: Transition {
                    EasedAnimation { property: "opacity"; to: 0; duration: Theme.duration(root.moveDuration) }
                    EasedAnimation { property: "scale"; to: root.enterScale; duration: Theme.duration(root.moveDuration) }
                }
                displaced: Transition {
                    EasedAnimation { property: "x"; duration: Theme.duration(root.moveDuration) }
                    // A card moved aside while it was still fading in must end up fully visible.
                    EasedAnimation { properties: "opacity,scale"; to: 1; duration: Theme.duration(root.moveDuration) }
                }

                delegate: Item {
                    id: slot

                    required property string path
                    required property int index

                    width: root.cardSize
                    height: ListView.view.height

                    PlaylistWallpaperCard {
                        y: root.stripPadding
                        title: root.titleOf(slot.path)
                        preview: root.previewOf(slot.path)
                        selected: root.isSelected(slot.path)
                        onActivated: root.itemActivated(slot.path)
                        onRemoveRequested: root.removeRequested(slot.index)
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
