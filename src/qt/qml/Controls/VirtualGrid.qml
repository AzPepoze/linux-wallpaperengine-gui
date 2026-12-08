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
    property color fadeColor: Theme.bgApp
    readonly property real cellWidth: root.itemWidth + root.gap
    readonly property real cellHeight: root.itemHeight + root.gap
    readonly property int columns: Math.max(1, Math.floor((root.width - 2 * root.padding + root.gap) / root.cellWidth))
    readonly property int warpDuration: 300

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
        cacheBuffer: root.cellHeight
        reuseItems: root.reuseItems
        clip: true
        model: root.model
        delegate: root.delegate
        boundsBehavior: Flickable.StopAtBounds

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
        visible: root.edgeFade
        anchors.fill: grid
        fadeColor: root.fadeColor
    }
}
