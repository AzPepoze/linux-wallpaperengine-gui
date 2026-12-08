import QtQuick
import QtQuick.Templates as T
import Wpe.Theme

T.ScrollBar {
    id: bar

    // ============================
    // Config
    // ============================
    readonly property int thickness: 6
    readonly property real minimumThumb: 0.05

    // ============================
    // State
    // ============================
    // Set to drive a standalone bar. Leave null when used as ScrollBar.vertical.
    property Flickable flickable: null

    // ============================
    // Main logic
    // ============================
    orientation: Qt.Vertical
    policy: T.ScrollBar.AsNeeded
    padding: 0
    minimumSize: bar.minimumThumb

    onPositionChanged: {
        if (bar.flickable && bar.pressed)
            bar.flickable.contentY = bar.flickable.originY + bar.position * bar.flickable.contentHeight
    }

    Binding {
        when: bar.flickable !== null
        target: bar
        property: "size"
        value: bar.flickable ? bar.flickable.visibleArea.heightRatio : 1
    }

    Binding {
        when: bar.flickable !== null
        target: bar
        property: "position"
        value: bar.flickable ? bar.flickable.visibleArea.yPosition : 0
    }

    background: Item {}

    contentItem: Rectangle {
        implicitWidth: bar.thickness
        implicitHeight: bar.thickness
        radius: bar.thickness / 2
        color: bar.hovered || bar.pressed ? Theme.btnPrimaryHoverBg : Theme.btnPrimaryBg
        opacity: bar.size < 1 ? 1 : 0
    }
}
