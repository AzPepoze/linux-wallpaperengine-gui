pragma Singleton

import QtQuick

QtObject {
    readonly property string keyPlaylist: "playlist"

    // revision keeps bindings reactive when the model reloads without a name change
    function findActive(playlists, name, revision) {
        void revision;
        if (playlists === null || name === "")
            return null;
        const found = playlists.find(name);
        return found.name === undefined ? null : found;
    }
}
