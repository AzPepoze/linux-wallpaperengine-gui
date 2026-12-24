import QtQuick
import LwpeGui.Preview
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Inputs
    // ============================
    property url source: ""
    property bool animate: true
    property bool cache: false
    property int fillMode: Image.PreserveAspectCrop
    property size sourceSize: Qt.size(0, 0)
    property bool asynchronous: true

    // ============================
    // State
    // ============================
    readonly property int stillFrameCount: 1
    readonly property bool useGif: root.animate && root.source.toString() !== ""
    readonly property bool animatedReady: root.useGif && preview.ready
    readonly property int status: root.animatedReady ? Image.Ready : stillImage.status
    readonly property bool playing: preview.playing
    readonly property int currentFrame: preview.currentFrame
    readonly property int frameCount: root.useGif ? preview.frameCount : root.stillFrameCount

    // ============================
    // Main logic
    // ============================
    Image {
        id: stillImage

        anchors.fill: parent
        source: root.source
        visible: !root.animatedReady
        asynchronous: root.asynchronous
        cache: root.cache
        fillMode: root.fillMode
        sourceSize: root.sourceSize
    }

    PreviewItem {
        id: preview

        anchors.fill: parent
        visible: root.useGif
        gifSource: root.useGif ? root.source : ""
        fillMode: root.fillMode
        active: root.animate && !Theme.performanceMode
    }
}
