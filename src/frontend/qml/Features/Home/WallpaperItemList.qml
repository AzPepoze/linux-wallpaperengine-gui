import QtQuick
import Wpe.Controls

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

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : implicitWidth
    height: parent ? parent.height : implicitHeight

    VirtualList {
        anchors.fill: parent
        model: root.model
        itemHeight: root.itemHeight
        gap: root.gap
        padding: root.padding
        transitionEnabled: root.transitionEnabled
        delegate: root.delegateFactory
    }
}
