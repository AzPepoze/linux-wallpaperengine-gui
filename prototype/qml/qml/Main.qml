pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects

ApplicationWindow {
    id: window

    // ============================
    // Config
    // ============================
    width: 1200
    height: 800
    visible: true
    title: "linux-wallpaperengine-gui (QML proto)"
    color: Qt.rgba(29 / 255, 29 / 255, 29 / 255, 1)
    font.family: "Inter"

    readonly property int contentPadding: 20
    readonly property int cellSize: 175
    readonly property int gridMargin: 10
    readonly property int cacheBufferPx: 350
    readonly property color emptyTextColor: Qt.rgba(1, 1, 1, 0.4)

    property var wallpaperModel: wallpapers
    property alias canvasItem: canvas

    // ============================
    // Main logic
    // ============================
    Shortcut {
        sequence: "F5"
        onActivated: window.wallpaperModel.reload()
    }

    Rectangle {
        id: canvas

        anchors.fill: parent
        color: window.color

        Item {
            id: content

            anchors.fill: parent
            anchors.margins: window.contentPadding

            GridView {
                id: grid

                anchors.fill: parent
                cellWidth: window.cellSize
                cellHeight: window.cellSize
                leftMargin: window.gridMargin
                topMargin: window.gridMargin
                rightMargin: window.gridMargin
                bottomMargin: window.gridMargin
                clip: true
                cacheBuffer: window.cacheBufferPx
                reuseItems: true
                model: window.wallpaperModel

                boundsBehavior: Flickable.StopAtBounds

                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: gridFade
                    maskThresholdMin: 0
                    maskSpreadAtMin: 1
                }

                ScrollBar.vertical: AppScrollBar {}

                SmoothWheelScroll {
                    flickable: grid
                }

                delegate: WallpaperCard {
                    required property var model

                    itemId: model.id
                    itemTitle: model.title
                    previewSource: model.preview
                    selected: model.selected
                    onActivated: window.wallpaperModel.apply(model.id)
                }
            }

            EdgeFadeMask {
                id: gridFade

                anchors.fill: grid
            }

            Text {
                anchors.centerIn: parent
                visible: window.wallpaperModel.count === 0
                text: "No wallpapers"
                color: window.emptyTextColor
            }
        }
    }
}
