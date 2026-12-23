import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

T.ScrollBar {
    id: bar

    // ============================
    // Config
    // ============================
    property int thickness: 6
    property color thumbColor: Theme.btnPrimaryBg
    property color thumbHoverColor: Theme.btnPrimaryHoverBg
    readonly property real minimumThumb: 0.05

    // ============================
    // State
    // ============================
    // Set to drive a standalone bar. Leave null when used as ScrollBar.vertical.
    property Flickable flickable: null

    // ============================
    // Main logic
    // ============================
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset, implicitContentHeight + topPadding + bottomPadding)
    orientation: Qt.Vertical
    policy: T.ScrollBar.AsNeeded
    padding: 0
    minimumSize: bar.minimumThumb

    onPositionChanged: {
        if (!bar.flickable || !bar.pressed)
            return
        if (bar.orientation === Qt.Vertical)
            bar.flickable.contentY = bar.flickable.originY + bar.position * bar.flickable.contentHeight
        else
            bar.flickable.contentX = bar.flickable.originX + bar.position * bar.flickable.contentWidth
    }

    Binding {
        when: bar.flickable !== null
        target: bar
        property: "size"
        value: bar.flickable ? (bar.orientation === Qt.Vertical ? bar.flickable.visibleArea.heightRatio : bar.flickable.visibleArea.widthRatio) : 1
    }

    Binding {
        when: bar.flickable !== null
        target: bar
        property: "position"
        value: bar.flickable ? (bar.orientation === Qt.Vertical ? bar.flickable.visibleArea.yPosition : bar.flickable.visibleArea.xPosition) : 0
    }

    background: Item {}

    contentItem: Rectangle {
        implicitWidth: bar.thickness
        implicitHeight: bar.thickness
        radius: bar.thickness / 2
        color: bar.hovered || bar.pressed ? bar.thumbHoverColor : bar.thumbColor
        opacity: bar.size < 1 ? 1 : 0
        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }
        Behavior on opacity {
            EasedAnimation { duration: Theme.durationBase }
        }
    }
}
