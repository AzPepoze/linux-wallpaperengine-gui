import QtQuick

Main {
    id: main

    // ============================
    // Config
    // ============================
    wallpaperModel: fakeModel

    // ============================
    // State
    // ============================
    ListModel {
        id: fakeModel

        Component.onCompleted: {
            for (let i = 0; i < 300; ++i)
                append({ "id": "w" + i, "title": "Wallpaper " + i, "preview": "", "selected": i === 3 })
        }

        function apply(itemId) {
        }

        function reload() {
        }
    }

    // ============================
    // Entry point
    // ============================
    Timer {
        interval: 2000
        running: true
        repeat: false
        onTriggered: main.canvasItem.grabToImage(function (result) {
            result.saveToFile("/tmp/proto-qml-check.png");
            Qt.quit();
        })
    }
}
