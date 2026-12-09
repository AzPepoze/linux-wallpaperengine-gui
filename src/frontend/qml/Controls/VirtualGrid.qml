import QtQuick
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property var model
    property Component delegate
    property real itemWidth: 160
    property real itemHeight: 120
    property real gap: 10
    property real padding: 10
    property bool reuseItems: true
    property bool warpEnabled: false
    property bool edgeFade: false
    readonly property real cellWidth: root.itemWidth + root.gap
    readonly property real cellHeight: root.itemHeight + root.gap
    readonly property int columns: Math.max(1, Math.floor((root.width - 2 * root.padding + root.gap) / root.cellWidth))
    readonly property int warpDuration: 300
    readonly property int scrollIdleMs: 150

    // ============================
    // State
    // ============================
    property int _anchorIndex: 0
    property real _anchorOffset: 0
    readonly property bool scrolling: grid.scrolling

    // ============================
    // Helpers
    // ============================
    function _markScrolling() {
        grid.scrolling = true;
        scrollIdle.restart();
    }

    // ============================
    // Helpers
    // ============================
    function _firstVisibleIndex() {
        const index = root.grid.indexAt(1, root.grid.contentY + 1);
        return index >= 0 ? index : root.grid.indexAt(1, root.grid.contentY + root.itemHeight / 2);
    }

    function _captureAnchor() {
        const index = root._firstVisibleIndex();
        const item = index >= 0 ? root.grid.itemAtIndex(index) : null;
        if (item === null)
            return;
        root._anchorIndex = index;
        root._anchorOffset = item.y - root.grid.contentY;
    }

    // GridView reflows every row when columns changes; re-scroll to the same
    // item row so the view stays put instead of jumping to another row.
    function _restoreAnchor() {
        if (root._anchorIndex === 0)
            return;
        root.grid.forceLayout();
        root.grid.positionViewAtIndex(root._anchorIndex, GridView.Beginning);
        const minY = root.grid.originY - root.grid.topMargin;
        const maxY = Math.max(minY, root.grid.originY + root.grid.contentHeight + root.grid.bottomMargin - root.grid.height);
        root.grid.contentY = Math.min(Math.max(root.grid.contentY - root._anchorOffset, minY), maxY);
    }

    onColumnsChanged: Qt.callLater(root._restoreAnchor)

    // ============================
    // Main logic
    // ============================
    readonly property alias grid: grid

    implicitWidth: root.cellWidth
    implicitHeight: root.cellHeight

    GridView {
        id: grid

        x: (root.width - width) / 2
        width: root.columns * root.cellWidth
        height: root.height
        cellWidth: root.cellWidth
        cellHeight: root.cellHeight
        topMargin: root.padding
        bottomMargin: root.padding
        cacheBuffer: root.cellHeight * 3
        reuseItems: root.reuseItems
        clip: true
        model: root.model
        delegate: root.delegate
        boundsBehavior: Flickable.StopAtBounds

        property bool scrolling: false
        readonly property bool warpActive: root.warpEnabled

        onContentYChanged: {
            root._markScrolling();
            root._captureAnchor();
        }

        move: Transition {
            enabled: root.warpEnabled
            NumberAnimation {
                properties: "x,y"
                duration: Theme.duration(root.warpDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }

        displaced: Transition {
            enabled: root.warpEnabled
            NumberAnimation {
                properties: "x,y"
                duration: Theme.duration(root.warpDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }
    }

    Timer {
        id: scrollIdle

        interval: root.scrollIdleMs
        onTriggered: grid.scrolling = false
    }

    SmoothWheelScroll {
        flickable: grid
        wheelScale: Theme.scrollSpeed
    }

    AppScrollBar {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        flickable: grid
    }

    EdgeFadeMask {
        source: grid
        maskEnabled: root.edgeFade
    }
}
