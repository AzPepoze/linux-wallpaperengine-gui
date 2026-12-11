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

    signal viewExitFinished()
    signal viewEnterFinished()

    function beginViewExit() {
        virtual.beginViewExit()
    }

    function beginViewEnter() {
        virtual.beginViewEnter()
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
        transitionEnabled: root.transitionEnabled
        viewSwitchEnabled: true
        delegate: root.delegateFactory

        onViewExitFinished: root.viewExitFinished()
        onViewEnterFinished: root.viewEnterFinished()
    }
}
