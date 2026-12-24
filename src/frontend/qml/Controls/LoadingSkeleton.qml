import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property real radius: Theme.radiusMd
    property color fillColor: Theme.previewPlaceholderBg
    readonly property int viewportPollMs: 200

    // ============================
    // State
    // ============================
    property real _shimmerSweep: 0
    property bool _onScreen: true
    readonly property bool animating: root.visible && root._onScreen && !Theme.performanceMode

    // ============================
    // Helpers
    // ============================
    function rectsOverlap(a, b) {
        return a.x < b.x + b.width && a.x + a.width > b.x && a.y < b.y + b.height && a.y + a.height > b.y
    }

    function sceneRect(item) {
        const origin = item.mapToItem(null, 0, 0)
        return Qt.rect(origin.x, origin.y, item.width, item.height)
    }

    // Same culling test as PreviewItem: inside the window and every clipping ancestor.
    function refreshViewport() {
        const rect = root.sceneRect(root)
        let top = root
        while (top.parent !== null)
            top = top.parent
        if (!root.rectsOverlap(rect, root.sceneRect(top))) {
            root._onScreen = false
            return
        }
        for (let ancestor = root.parent; ancestor !== null; ancestor = ancestor.parent) {
            if (ancestor.clip && !root.rectsOverlap(rect, root.sceneRect(ancestor))) {
                root._onScreen = false
                return
            }
        }
        root._onScreen = true
    }

    // ============================
    // Main logic
    // ============================
    onVisibleChanged: {
        if (root.visible)
            root.refreshViewport()
    }
    onXChanged: root.refreshViewport()
    onYChanged: root.refreshViewport()
    onWidthChanged: root.refreshViewport()
    onHeightChanged: root.refreshViewport()
    Component.onCompleted: root.refreshViewport()

    Timer {
        interval: root.viewportPollMs
        repeat: true
        running: root.visible
        onTriggered: root.refreshViewport()
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.fillColor
        clip: true

        Rectangle {
            id: shimmer

            objectName: "cardSkeletonShimmer"

            width: parent.width
            height: parent.height
            // Fraction sweep: the band range follows the live width, not the width when the animation started.
            x: -width + root._shimmerSweep * (parent.width + width)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Theme.tintStrong }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    NumberAnimation {
        target: root
        property: "_shimmerSweep"
        from: 0
        to: 1
        duration: Theme.durationShimmer
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.bezierCurve
        loops: Animation.Infinite
        running: root.animating
    }
}
