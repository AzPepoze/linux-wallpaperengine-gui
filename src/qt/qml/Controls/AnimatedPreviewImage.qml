import QtQuick
import Wpe.Theme

Item {
    id: root

    // ============================
    // Inputs
    // ============================
    property url source: ""
    property bool animate: true
    property bool scrolling: false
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
    // AnimatedSprite has no status property (Qt 6.12), so stripReady gates on a hidden probe Image.
    readonly property bool useStrip: root.stripSource !== "" && root.stripFrameWidth > 0 && root.stripFrameHeight > 0 && root.stripFrameCount > 1 && root.stripFrameDurationMs > 0
    readonly property bool stripReady: root.useStrip && stripProbe.status === Image.Ready
    // Strip loop counts follow GIF semantics (0/missing = infinite, -1 = play once, n = n+1 plays);
    // AnimatedSprite loops is a play count with AnimatedSprite.Infinite (-1) for endless playback.
    readonly property int spriteLoops: root.stripLoops === 0 ? AnimatedSprite.Infinite : (root.stripLoops < 0 ? 1 : root.stripLoops + 1)
    readonly property int status: root.useStrip ? posterImage.status : fallbackImage.status
    readonly property bool playing: root.useStrip ? sprite.running : fallbackImage.playing
    readonly property int currentFrame: root.useStrip ? sprite.currentFrame : fallbackImage.currentFrame
    readonly property int frameCount: root.useStrip ? sprite.frameCount : fallbackImage.frameCount

    // ============================
    // Main logic
    // ============================
    Image {
        id: posterImage

        anchors.fill: parent
        source: root.useStrip ? (root.posterSource !== "" ? root.posterSource : root.source) : ""
        visible: root.useStrip && !root.stripReady
        asynchronous: root.asynchronous
        cache: root.cache
        fillMode: root.fillMode
        sourceSize: root.sourceSize
    }

    Image {
        id: stripProbe

        anchors.fill: parent
        source: root.useStrip ? root.stripSource : ""
        visible: false
        asynchronous: true
        cache: true
    }

    AnimatedImage {
        id: fallbackImage

        anchors.fill: parent
        source: root.useStrip ? "" : root.source
        visible: !root.useStrip
        playing: !root.useStrip && root.animate && !root.scrolling && !Theme.performanceMode && fallbackImage.status === AnimatedImage.Ready
        asynchronous: root.asynchronous
        cache: root.cache
        fillMode: root.fillMode
        sourceSize: root.sourceSize
    }

    AnimatedSprite {
        id: sprite

        anchors.fill: parent
        source: root.useStrip ? root.stripSource : ""
        frameWidth: root.stripFrameWidth
        frameHeight: root.stripFrameHeight
        frameCount: root.stripFrameCount
        frameDuration: root.stripFrameDurationMs
        interpolate: false
        loops: root.spriteLoops
        visible: root.stripReady
        running: root.stripReady && root.animate && !root.scrolling && !Theme.performanceMode
    }
}
