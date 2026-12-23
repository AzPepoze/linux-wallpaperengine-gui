pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Features.Display
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property string randomAllName: "Random All"
    readonly property string noneName: ""
    readonly property string allDisplaysLabel: "all displays"
    readonly property string defaultDisplayLabel: "display"
    readonly property string intervalUpdatedSuffix: " updated"
    readonly property string playingSeparator: ", "
    readonly property string keyInterval: "playlistInterval"
    readonly property string keyPlaylist: "playlist"
    readonly property int saveDelayMs: 500
    readonly property int defaultRandomInterval: 1
    readonly property int intervalDecimals: 2
    readonly property int intervalStep: 5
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

    // ============================
    // Signals
    // ============================
    signal wallpaperSelected(string folder)

    // ============================
    // State
    // ============================
    property string openName: ""
    property string playingName: ""
    property real randomInterval: root.defaultRandomInterval
    property string intervalText: "0"
    property string intervalName: ""
    property int playlistRevision: 0
    property string pendingKind: ""
    property string pendingName: ""
    property string pendingOldName: ""

    readonly property var activePlaylist: PlaylistState.findActive(root.playlists, root.openName, root.playlistRevision)
    readonly property bool hasActive: root.activePlaylist !== null
    readonly property var playlistItems: root.hasActive ? root.activePlaylist.items : []
    readonly property bool isRandom: root.openName === root.randomAllName
    readonly property bool isPlayingRandom: root.playingName === root.randomAllName
    readonly property bool isOpenPlaying: root.openName !== root.noneName && root.openName === root.playingName
    readonly property bool canPlay: root.isRandom || (root.hasActive && root.playlistItems.length > 0)
    readonly property real tempInterval: Number(root.intervalText) || 0
    readonly property var summaries: root.buildSummaries(root.playlistRevision)

    // ============================
    // Helpers
    // ============================
    function label(key, params) {
        return Strings.tr(root.i18n, key, params);
    }

    function toast(message, type) {
        ToastManager.show(message, type);
    }

    function buildSummaries(revision) {
        void revision;
        return root.playlists.summaries();
    }

    function isKnown(name) {
        return name === root.randomAllName || PlaylistState.findActive(root.playlists, name, root.playlistRevision) !== null;
    }

    function startName() {
        if (root.isKnown(root.playingName))
            return root.playingName;
        if (root.summaries.length > 0)
            return root.summaries[0].name;
        return root.randomAllName;
    }

    function nameText(name) {
        return name === root.randomAllName ? root.label("playlist.settings.randomAll") : name;
    }

    function countOf(name) {
        const playlist = PlaylistState.findActive(root.playlists, name, root.playlistRevision);
        return playlist === null ? 0 : playlist.items.length;
    }

    function countText(name) {
        if (name === root.randomAllName)
            return root.label("playlist.view.allWallpapers");
        const count = root.countOf(name);
        if (count === 1)
            return root.label("playlist.view.countOne");
        return root.label("playlist.view.count", {count: count});
    }

    function statusText(name) {
        const text = root.countText(name);
        if (name !== root.playingName)
            return text;
        return text + root.playingSeparator + root.label("playlist.view.playing");
    }

    function coverOf(name) {
        const playlist = PlaylistState.findActive(root.playlists, name, root.playlistRevision);
        if (playlist === null || playlist.items.length === 0)
            return "";
        return root.previewFor(playlist.items[0]);
    }

    function fileNameOf(path) {
        const parts = path.split(/[\/\\]/);
        return parts[parts.length - 1];
    }

    function entryOf(path) {
        const id = root.playlists.wallpaperIdFromItem(path);
        return id ? wallpaperLookup.entryFor(id) : null;
    }

    function titleFor(path) {
        const entry = root.entryOf(path);
        if (!entry)
            return root.fileNameOf(path);
        return entry.title || root.playlists.wallpaperIdFromItem(path);
    }

    function previewFor(path) {
        const entry = root.entryOf(path);
        return entry ? entry.preview : "";
    }

    function displayLabel() {
        if (root.screens.cloneMode)
            return root.allDisplaysLabel;
        return root.screens.selectedScreen || root.defaultDisplayLabel;
    }

    function startedMessage(name) {
        if (root.isRandom)
            return root.label("playlist.messages.startedRandom", {display: root.displayLabel()});
        return root.label("playlist.messages.startedPlaylist", {display: root.displayLabel(), name: name});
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

    function restoreInterval() {
        if (intervalTimer.running)
            return;
        if (root.hasActive) {
            root.setIntervalText(root.roundedMinutes(root.activePlaylist.intervalMinutes));
        } else if (root.isRandom) {
            if (root.isPlayingRandom)
                root.setIntervalText(root.savedInterval() || root.defaultRandomInterval);
            else
                root.setIntervalText(root.randomInterval);
        }
    }

    function setPlaying(name) {
        root.playingName = name;
        root.settings.setValue(root.keyPlaylist, name);
    }

    function setPending(kind, name, oldName) {
        root.pendingKind = kind;
        root.pendingName = name;
        root.pendingOldName = oldName;
    }

    function saveInterval() {
        const name = root.intervalName;
        const minutes = root.tempInterval;
        if (name === root.randomAllName) {
            root.randomInterval = minutes;
            if (!root.isPlayingRandom)
                return;
        }
        if (name === root.playingName)
            root.setInterval(minutes);
        root.playlists.updateInterval(name, minutes, root.screens.cloneMode, root.screens.selectedScreen);
        root.toast(root.label("playlist.settings.interval") + root.intervalUpdatedSuffix, "success");
    }

    function flushInterval() {
        if (!intervalTimer.running)
            return;
        intervalTimer.stop();
        root.saveInterval();
    }

    function resolvePending() {
        const kind = root.pendingKind;
        root.pendingKind = "";
        if (kind === root.pendingCreated) {
            root.open(root.pendingName);
            root.toast(root.label("playlist.messages.created"), "success");
        } else if (kind === root.pendingRenamed) {
            if (root.playingName === root.pendingOldName)
                root.setPlaying(root.pendingName);
            root.open(root.pendingName);
            root.toast(root.label("playlist.messages.renamed"), "success");
        } else if (kind === root.pendingDeleted) {
            root.open(root.startName());
            root.toast(root.label("playlist.messages.deleted"), "success");
        } else if (kind === root.pendingItemRemoved) {
            root.toast(root.label("playlist.messages.itemRemoved"), "success");
        }
    }

    function ensureOpen() {
        if (!root.isKnown(root.openName))
            root.open(root.startName());
    }

    function handlePlaylistsChanged() {
        root.playlistRevision += 1;
        root.resolvePending();
        root.ensureOpen();
        root.restoreInterval();
    }

    // ============================
    // Main logic
    // ============================
    // Opening a playlist only shows it. Play and Stop are the only actions that start or stop playback.
    function open(name) {
        root.flushInterval();
        root.openName = name;
        root.restoreInterval();
    }

    function editInterval(text) {
        root.intervalText = text;
        root.intervalName = root.openName;
        intervalTimer.restart();
    }

    function setMinutes(value) {
        root.editInterval(String(value));
    }

    function stepDown() {
        root.setMinutes(Math.max(1, root.tempInterval - root.intervalStep));
    }

    function stepUp() {
        const next = root.tempInterval === 1 ? root.intervalStep : root.tempInterval + root.intervalStep;
        root.setMinutes(next);
    }

    function play() {
        if (!root.canPlay)
            return;
        const name = root.openName;
        const minutes = root.tempInterval;
        root.setPlaying(name);
        if (root.isRandom)
            root.randomInterval = minutes;
        root.setInterval(minutes);
        root.playlists.start(name, minutes, root.screens.cloneMode, root.screens.selectedScreen);
        root.toast(root.startedMessage(name), "success");
    }

    function stop() {
        root.setPlaying(root.noneName);
        root.setInterval(0);
        root.playlists.stop(root.screens.cloneMode, root.screens.selectedScreen);
        root.restoreInterval();
    }

    function create(name) {
        root.playlists.create(name);
        root.setPending(root.pendingCreated, name, "");
    }

    function rename(newName) {
        if (!root.hasActive)
            return;
        root.playlists.rename(root.openName, newName);
        root.setPending(root.pendingRenamed, newName, root.openName);
    }

    function deleteOpen() {
        if (!root.hasActive)
            return;
        if (root.isOpenPlaying)
            root.stop();
        root.playlists.remove(root.openName);
        root.setPending(root.pendingDeleted, root.openName, "");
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
        if (!entry)
            return;
        root.playlists.toggleWallpaper(root.openName, folderId, entry.folderPath, file || root.defaultWallpaperFile);
    }

    function removeItem(position) {
        if (!root.hasActive)
            return;
        root.playlists.removeItem(root.openName, position);
        root.setPending(root.pendingItemRemoved, root.openName, "");
    }

    function reorder(items) {
        if (!root.hasActive)
            return;
        root.playlists.setItems(root.openName, items);
    }

    function activateItem(path) {
        const id = root.playlists.wallpaperIdFromItem(path);
        if (id && wallpaperLookup.hasId(id))
            root.wallpaperSelected(id);
    }

    // ============================
    // Connections and timers
    // ============================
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
            root.playingName = String(root.settings.value(root.keyPlaylist) || "");
            root.restoreInterval();
        }

        function onValueChanged(key, value) {
            if (key === root.keyPlaylist) {
                root.playingName = String(value || "");
                root.restoreInterval();
            }
        }
    }

    Component.onCompleted: {
        root.playingName = String(root.settings.value(root.keyPlaylist) || "");
        root.restoreInterval();
    }
}
