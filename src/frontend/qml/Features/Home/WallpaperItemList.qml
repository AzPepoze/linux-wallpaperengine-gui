import QtQuick
import LwpeGui.Controls

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int itemHeight: 144
    readonly property int gap: 10
    readonly property int padding: 20

    // ============================
    // Inputs
    // ============================
    required property var model
    required property var delegateFactory
    property bool transitionEnabled: false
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

    VirtualList {
        id: virtual

        anchors.fill: parent
        model: root.model
        itemHeight: root.itemHeight
        gap: root.gap
        padding: root.padding
        headerSpace: root.headerSpace
        transitionEnabled: root.transitionEnabled
        viewSwitchEnabled: true
        delegate: root.delegateFactory

        onViewExitFinished: root.viewExitFinished()
        onViewEnterFinished: root.viewEnterFinished()
    }
}
