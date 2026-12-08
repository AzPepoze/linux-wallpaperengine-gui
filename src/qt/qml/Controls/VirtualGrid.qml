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
    readonly property var warpCurve: [0.25, 1, 0.5, 1, 1, 1]
    readonly property real warpMinMs: 200
    readonly property real warpMaxMs: 500
    readonly property real warpMsPerPx: 0.7
    readonly property real warpMaxPx: 800

    // ============================
    // State
    // ============================
    property int _anchorIndex: 0
    property real _anchorOffset: 0
    property int _lastColumns: 0
    property int _warpFromColumns: 0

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

    // Electron's warp runs after a column change: each card slides from its old cell.
    function warpOffsetX(index) {
        const from = root._warpFromColumns > 0 ? root._warpFromColumns : root.columns;
        return ((index % from) - (index % root.columns)) * root.cellWidth;
    }

    function warpOffsetY(index) {
        const from = root._warpFromColumns > 0 ? root._warpFromColumns : root.columns;
        return (Math.floor(index / from) - Math.floor(index / root.columns)) * root.cellHeight;
    }

    function warpActive(dx, dy) {
        return root.warpEnabled && Math.abs(dx) <= root.warpMaxPx && Math.abs(dy) <= root.warpMaxPx;
    }

    function warpDurationFor(dx, dy) {
        const distance = Math.hypot(dx, dy);
        return Theme.duration(Math.min(root.warpMaxMs, Math.max(root.warpMinMs, distance * root.warpMsPerPx)));
    }

    signal columnsWarped()

    onColumnsChanged: {
        root._warpFromColumns = root._lastColumns;
        root._lastColumns = root.columns;
        root.columnsWarped();
        Qt.callLater(root._restoreAnchor);
    }

    Component.onCompleted: root._lastColumns = root.columns

    // ============================
    // Main logic
    // ============================
    readonly property alias grid: grid

    Component {
        id: cellComponent

        Item {
            id: cell

            readonly property real warpDx: root.warpOffsetX(index)
            readonly property real warpDy: root.warpOffsetY(index)
            property real slideX: 0
            property real slideY: 0

            width: root.itemWidth
            height: root.itemHeight
            transform: Translate {
                x: cell.slideX
                y: cell.slideY
            }

            Connections {
                target: root
                function onColumnsWarped() {
                    if (root.warpActive(cell.warpDx, cell.warpDy))
                        slideAnimation.restart();
                }
            }

            ParallelAnimation {
                id: slideAnimation

                NumberAnimation {
                    target: cell
                    property: "slideX"
                    from: cell.warpDx
                    to: 0
                    duration: root.warpDurationFor(cell.warpDx, cell.warpDy)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: root.warpCurve
                }
                NumberAnimation {
                    target: cell
                    property: "slideY"
                    from: cell.warpDy
                    to: 0
                    duration: root.warpDurationFor(cell.warpDx, cell.warpDy)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: root.warpCurve
                }
            }

            Loader {
                anchors.fill: parent
                sourceComponent: root.delegate
            }
        }
    }

    GridView {
        id: grid

        x: (root.width - width) / 2
        width: root.columns * root.cellWidth
        height: root.height
        cellWidth: root.cellWidth
        cellHeight: root.cellHeight
        topMargin: root.padding
        bottomMargin: root.padding
        cacheBuffer: root.cellHeight
        reuseItems: root.reuseItems
        clip: true
        model: root.model
        delegate: cellComponent
        boundsBehavior: Flickable.StopAtBounds

        onContentYChanged: root._captureAnchor()

        move: Transition {
            enabled: root.warpEnabled
            NumberAnimation {
                properties: "x,y"
                duration: Theme.duration(root.warpDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.warpCurve
            }
        }

        displaced: Transition {
            enabled: root.warpEnabled
            NumberAnimation {
                properties: "x,y"
                duration: Theme.duration(root.warpDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.warpCurve
            }
        }
    }

    SmoothWheelScroll {
        flickable: grid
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
