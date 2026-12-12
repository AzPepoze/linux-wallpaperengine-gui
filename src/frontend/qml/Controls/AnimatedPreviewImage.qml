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
    property url posterSource: ""
    property url stripSource: ""
    property int stripFrameWidth: 0
    property int stripFrameHeight: 0
    property int stripFrameCount: 0
    property int stripFrameDurationMs: 0
    property int stripLoops: 0
    property bool cache: false
    property int fillMode: Image.PreserveAspectCrop
    property size sourceSize: Qt.size(0, 0)
    property bool asynchronous: true

    // ============================
    // State
    // ============================
    readonly property int stillFrameCount: 1
    readonly property bool useStrip: root.stripSource.toString() !== "" && root.stripFrameWidth > 0 && root.stripFrameHeight > 0 && root.stripFrameCount > 1 && root.stripFrameDurationMs > 0
    readonly property bool useGif: !root.useStrip && root.animate && root.source.toString() !== ""
    readonly property bool animatedReady: (root.useStrip || root.useGif) && preview.ready
    readonly property bool stripReady: root.useStrip && preview.ready
    readonly property int status: root.animatedReady ? Image.Ready : posterImage.status
    readonly property bool playing: preview.playing
    readonly property int currentFrame: preview.currentFrame
    readonly property int frameCount: root.useStrip || root.useGif ? preview.frameCount : root.stillFrameCount

    // ============================
    // Main logic
    // ============================
    Image {
        id: posterImage

        anchors.fill: parent
        source: (root.useStrip || root.useGif) && root.posterSource.toString() !== "" ? root.posterSource : root.source
        visible: !root.animatedReady
        asynchronous: root.asynchronous
        cache: root.cache
        fillMode: root.fillMode
        sourceSize: root.sourceSize
    }

    PreviewItem {
        id: preview

        anchors.fill: parent
        visible: root.useStrip || root.useGif
        stripSource: root.useStrip ? root.stripSource : ""
        stripFrameWidth: root.stripFrameWidth
        stripFrameHeight: root.stripFrameHeight
        stripFrameCount: root.stripFrameCount
        stripFrameDurationMs: root.stripFrameDurationMs
        stripLoops: root.stripLoops
        gifSource: root.useGif ? root.source : ""
        fillMode: root.fillMode
        active: root.animate && !Theme.performanceMode
    }
}
