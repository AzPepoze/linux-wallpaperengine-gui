import QtQuick
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property var model
    property Component delegate
    property real itemHeight: 56
    property real gap: 8
    property real padding: 20
    property bool reuseItems: true
    readonly property real cellHeight: root.itemHeight + root.gap

    // ============================
    // Main logic
    // ============================
    readonly property alias list: list

    implicitWidth: 320
    implicitHeight: root.cellHeight

    ListView {
        id: list

        anchors.fill: parent
        spacing: root.gap
        topMargin: root.padding
        bottomMargin: root.padding
        leftMargin: root.padding
        rightMargin: root.padding
        cacheBuffer: root.cellHeight * 2
        reuseItems: root.reuseItems
        clip: true
        model: root.model
        delegate: root.delegate
        boundsBehavior: Flickable.StopAtBounds
    }

    SmoothWheelScroll {
        flickable: list
        wheelScale: Theme.scrollSpeed
    }

    AppScrollBar {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        flickable: list
    }
}
