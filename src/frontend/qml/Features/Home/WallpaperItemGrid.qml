import QtQuick
import Wpe.Controls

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

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : implicitWidth
    height: parent ? parent.height : implicitHeight

    VirtualGrid {
        anchors.fill: parent
        model: root.model
        itemWidth: root.itemSize
        itemHeight: root.itemSize
        gap: root.gap
        warpEnabled: root.warpEnabled && !root.performanceMode
        transitionEnabled: root.transitionEnabled
        delegate: root.delegateFactory
    }
}
