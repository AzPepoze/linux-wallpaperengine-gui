pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    // ============================
    // Inputs
    // ============================
    required property var wallpapers

    // ============================
    // Helpers
    // ============================
    function entryFor(id) {
        for (let i = 0; i < rows.count; i++) {
            const row = rows.itemAt(i);
            if (row.folderId === id) {
                return row;
            }
        }
        return null;
    }

    function previewFor(id) {
        const entry = root.entryFor(id);
        return entry ? entry.preview : "";
    }

    function hasId(id) {
        return root.entryFor(id) !== null;
    }

    // ============================
    // Main logic
    // ============================
    visible: false

    Repeater {
        id: rows

        model: root.wallpapers

        Item {
            required property string folderId
            required property string title
            required property string preview
            required property string folderPath
            property bool previewIsThumb: false
            property string poster: ""
            property string strip: ""
            property int stripFrameWidth: 0
            property int stripFrameHeight: 0
            property int stripFrameCount: 0
            property int stripFrameDurationMs: 0
            property int stripLoopCount: 0
        }
    }
}
