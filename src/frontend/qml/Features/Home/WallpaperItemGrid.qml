import QtQuick
import LwpeGui.Controls

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int itemSize: 170
    readonly property int gap: 5

    // ============================
    // Inputs
    // ============================
    required property var model
    required property var delegateFactory
    property bool warpEnabled: false
    property bool transitionEnabled: false
    property bool performanceMode: false
    property real headerSpace: 0

    signal viewExitFinished()
    signal viewEnterFinished()

    function beginViewExit() {
        virtual.beginViewExit()
    }

    function beginViewEnter() {
        virtual.beginViewEnter()
    }

    readonly property real scrolled: virtual.scrolled

    function scrollToTop() {
        virtual.scrollToTop()
    }

    function forwardWheel(event) {
        virtual.forwardWheel(event)
    }

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : implicitWidth
    height: parent ? parent.height : implicitHeight

    VirtualGrid {
        id: virtual

        anchors.fill: parent
        model: root.model
        itemWidth: root.itemSize
        itemHeight: root.itemSize
        gap: root.gap
        warpEnabled: root.warpEnabled && !root.performanceMode
        headerSpace: root.headerSpace
        transitionEnabled: root.transitionEnabled
        viewSwitchEnabled: true
        delegate: root.delegateFactory

        onViewExitFinished: root.viewExitFinished()
        onViewEnterFinished: root.viewEnterFinished()
    }
}
