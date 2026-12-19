pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import LwpeGui.Controls
import LwpeGui.Theme
import LwpeGui.Features.Display
import LwpeGui.Layout
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property string randomAllName: "Random All"
    readonly property string noneName: ""
    readonly property string itemsWord: "items"
    readonly property string allDisplaysLabel: "all displays"
    readonly property string defaultDisplayLabel: "display"
    readonly property string intervalUpdatedSuffix: " updated"
    readonly property string keyInterval: "playlistInterval"
    readonly property int saveDelayMs: 500
    readonly property int defaultRandomInterval: 1
    readonly property int intervalDecimals: 2
    readonly property int minHeight: 240
    readonly property int panelSpacing: 20
    readonly property int panelPaddingX: 20
    readonly property int panelPaddingBottom: 20
    readonly property int panelMarginBottom: 20
    readonly property int slideOffset: 20
    readonly property int slideMs: 300
    readonly property string defaultWallpaperFile: "scene.pkg"
    readonly property string pendingCreated: "created"
    readonly property string pendingRenamed: "renamed"
    readonly property string pendingDeleted: "deleted"
    readonly property string pendingItemRemoved: "itemRemoved"

    // ============================
    // Inputs
    // ============================
    required property var i18n
    required property var playlists
    required property var settings
    required property var screens
    required property var wallpapers
    property string selectedFolder: ""
    property bool shown: true

    // ============================
    // Signals
    // ============================
    signal wallpaperSelected(string folder)

    // ============================
    // State
    // ============================
    property string playlistName: ""
    property int playlistRevision: 0
    property string intervalText: "0"
    property string pendingKind: ""
    property string pendingName: ""

    readonly property var activePlaylist: PlaylistState.findActive(root.playlists, root.playlistName, root.playlistRevision)
    readonly property bool hasActive: root.activePlaylist !== null
    readonly property string activeName: root.hasActive ? root.activePlaylist.name : ""
    readonly property var playlistItems: root.hasActive ? root.activePlaylist.items : []
    readonly property bool isRandom: root.playlistName === root.randomAllName
    readonly property real tempInterval: Number(root.intervalText) || 0
    readonly property var playlistOptions: root.buildOptions(root.playlistRevision, root.i18n.revision)
    readonly property real contentHeight: Math.max(root.minHeight, body.implicitHeight) + root.panelPaddingBottom

    // ============================
    // Helpers
    // ============================
    function label(key, params) {
        return Strings.tr(root.i18n, key, params);
    }

    function toast(message, type) {
        ToastManager.show(message, type);
    }

    function optionFor(entry) {
        return {value: entry.name, label: entry.name + " (" + entry.count + " " + root.itemsWord + ")"};
    }

    function buildOptions(revision, language) {
        void revision;
        void language;
        const summaries = root.playlists.summaries().map(root.optionFor);
        return [
            {value: root.noneName, label: root.label("playlist.settings.none")},
            {value: root.randomAllName, label: root.label("playlist.settings.randomAll")}
        ].concat(summaries);
    }

    function roundedMinutes(value) {
        const factor = Math.pow(10, root.intervalDecimals);
        return Math.round(value * factor) / factor;
    }

    function savedInterval() {
        return Number(root.settings.value(root.keyInterval)) || 0;
    }

    function setInterval(value) {
        root.settings.setValue(root.keyInterval, value);
    }

    function setIntervalText(value) {
        root.intervalText = String(value);
    }

    function displayLabel() {
        if (root.screens.cloneMode) {
            return root.allDisplaysLabel;
        }
        return root.screens.selectedScreen || root.defaultDisplayLabel;
    }

    function startPlaylist(name, minutes) {
        root.playlists.start(name, minutes, root.screens.cloneMode, root.screens.selectedScreen);
    }

    function stopPlaylist() {
        root.playlists.stop(root.screens.cloneMode, root.screens.selectedScreen);
    }

    function restoreInterval() {
        if (root.hasActive) {
            root.setIntervalText(root.savedInterval() || root.roundedMinutes(root.activePlaylist.intervalMinutes));
        } else if (root.isRandom) {
            root.setIntervalText(root.savedInterval() || root.defaultRandomInterval);
        }
    }

    function syncFromSettings() {
        root.playlistName = String(root.settings.value(PlaylistState.keyPlaylist) || "");
        root.restoreInterval();
    }

    function applyPlayback() {
        if (root.hasActive && root.playlistItems.length > 0) {
            root.startPlaylist(root.activeName, root.tempInterval);
            root.toast(root.label("playlist.messages.startedPlaylist", {display: root.displayLabel(), name: root.activeName}), "success");
        } else if (root.isRandom) {
            root.startPlaylist(root.randomAllName, root.tempInterval);
            root.toast(root.label("playlist.messages.startedRandom", {display: root.displayLabel()}), "success");
        } else {
            root.stopPlaylist();
        }
    }

    function selectPlaylist(name) {
        root.playlistName = name;
        root.settings.setValue(PlaylistState.keyPlaylist, name);
        if (root.hasActive) {
            root.setIntervalText(root.roundedMinutes(root.activePlaylist.intervalMinutes));
            root.setInterval(root.tempInterval);
        } else if (root.isRandom) {
            if (!root.savedInterval()) {
                root.setInterval(root.defaultRandomInterval);
            }
            root.setIntervalText(root.savedInterval());
        } else {
            root.setInterval(0);
        }
        root.applyPlayback();
    }

    function editInterval(text) {
        root.intervalText = text;
        intervalTimer.restart();
    }

    function saveInterval() {
        if (!root.hasActive && !root.isRandom) {
            return;
        }
        root.setInterval(root.tempInterval);
        root.playlists.updateInterval(root.activeName || root.randomAllName, root.tempInterval,
                                      root.screens.cloneMode, root.screens.selectedScreen);
        root.toast(root.label("playlist.settings.interval") + root.intervalUpdatedSuffix, "success");
    }

    function setPending(kind, name) {
        root.pendingKind = kind;
        root.pendingName = name;
    }

    function createPlaylist(name) {
        root.playlists.create(name);
        root.setPending(root.pendingCreated, name);
    }

    function renamePlaylist(newName) {
        if (!root.hasActive) {
            return;
        }
        root.playlists.rename(root.activeName, newName);
        root.setPending(root.pendingRenamed, newName);
    }

    function deletePlaylist() {
        if (!root.hasActive) {
            return;
        }
        root.playlists.remove(root.activeName);
        root.setPending(root.pendingDeleted, root.activeName);
    }

    function removeItem(position) {
        if (!root.hasActive) {
            return;
        }
        root.playlists.removeItem(root.activeName, position);
        root.setPending(root.pendingItemRemoved, root.activeName);
    }

    function activateItem(path) {
        const id = root.playlists.wallpaperIdFromItem(path);
        if (id && wallpaperLookup.hasId(id)) {
            root.wallpaperSelected(id);
        }
    }

    function addWallpaper(folderId, file) {
        if (root.isRandom) {
            root.toast(root.label("playlist.messages.cannotAddToRandom"), "info");
            return;
        }
        if (!root.hasActive) {
            root.toast(root.label("playlist.messages.selectPlaylistFirst"), "info");
            return;
        }
        const entry = wallpaperLookup.entryFor(folderId);
        if (!entry) {
            return;
        }
        root.playlists.toggleWallpaper(root.activeName, folderId, entry.folderPath, file || root.defaultWallpaperFile);
    }

    function resolvePending() {
        const kind = root.pendingKind;
        const name = root.pendingName;
        root.pendingKind = "";
        if (kind === root.pendingCreated) {
            settingsPanel.cancel();
            root.selectPlaylist(name);
            root.toast(root.label("playlist.messages.created"), "success");
        } else if (kind === root.pendingRenamed) {
            settingsPanel.cancel();
            root.playlistName = name;
            root.settings.setValue(PlaylistState.keyPlaylist, name);
            root.restoreInterval();
            root.toast(root.label("playlist.messages.renamed"), "success");
        } else if (kind === root.pendingDeleted) {
            root.selectPlaylist(root.noneName);
            root.toast(root.label("playlist.messages.deleted"), "success");
        } else if (kind === root.pendingItemRemoved) {
            root.toast(root.label("playlist.messages.itemRemoved"), "success");
        }
    }

    function handlePlaylistsChanged() {
        root.playlistRevision += 1;
        root.resolvePending();
        if (!intervalTimer.running) {
            root.restoreInterval();
        }
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: root.contentHeight + root.panelMarginBottom

    WallpaperIndex {
        id: wallpaperLookup

        wallpapers: root.wallpapers
    }

    Timer {
        id: intervalTimer

        interval: root.saveDelayMs
        onTriggered: root.saveInterval()
    }

    Connections {
        target: root.playlists

        function onPlaylistsChanged() {
            root.handlePlaylistsChanged();
        }

        function onErrorOccurred(message) {
            root.pendingKind = "";
            root.toast(message, "error");
        }

        function onNoticed(message, type) {
            root.toast(message, type);
        }
    }

    Connections {
        target: root.settings

        function onLoaded() {
            root.syncFromSettings();
        }

        function onValueChanged(key, value) {
            if (key === PlaylistState.keyPlaylist) {
                root.playlistName = String(value || "");
                root.restoreInterval();
            }
        }
    }

    Component.onCompleted: root.syncFromSettings()

    Item {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: root.contentHeight
        clip: true
        opacity: root.shown ? 1 : 0
        y: root.shown ? 0 : -root.slideOffset
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.duration(root.slideMs)
                easing.type: Easing.OutCubic
            }
        }

        Behavior on y {
            NumberAnimation {
                duration: Theme.duration(root.slideMs)
                easing.type: Easing.OutCubic
            }
        }

        RowLayout {
            id: body

            visible: !root.playlists.configMissing
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.panelPaddingX
            anchors.rightMargin: root.panelPaddingX
            anchors.bottomMargin: root.panelPaddingBottom
            spacing: root.panelSpacing

            PlaylistSettingsPanel {
                id: settingsPanel

                Layout.preferredWidth: settingsPanel.implicitWidth
                Layout.alignment: Qt.AlignTop
                i18n: root.i18n
                playlistOptions: root.playlistOptions
                playlistName: root.playlistName
                activeName: root.activeName
                hasActive: root.hasActive
                isRandom: root.isRandom
                intervalText: root.intervalText
                onPlaylistSelected: (name) => root.selectPlaylist(name)
                onCreateRequested: (name) => root.createPlaylist(name)
                onRenameRequested: (name) => root.renamePlaylist(name)
                onDeleteRequested: root.deletePlaylist()
                onIntervalEdited: (text) => root.editInterval(text)
            }

            PlaylistWallpapersPanel {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                playlists: root.playlists
                wallpaperIndex: wallpaperLookup
                hasActive: root.hasActive
                items: root.playlistItems
                selectedFolder: root.selectedFolder
                onItemActivated: (path) => root.activateItem(path)
                onRemoveRequested: (position) => root.removeItem(position)
            }
        }

        StatusState {
            objectName: "playlistConfigWarning"

            anchors.centerIn: parent
            visible: root.playlists.configMissing
            severity: "error"
            icon: "warning"
            title: root.label("warnings.path.weConfigTitle")
            message: root.label("warnings.path.weConfigDesc")
            actionText: root.label("warnings.path.weConfigAction")
            onActionTriggered: Navigation.setView("settings")
        }
    }
}
