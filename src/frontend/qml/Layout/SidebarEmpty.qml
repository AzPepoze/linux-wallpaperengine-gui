import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int paddingX: 12
    readonly property int paddingY: 24
    readonly property int spacing: 12
    readonly property int iconSize: 56
    readonly property int titleSize: 17
    readonly property int riseDistance: 8
    readonly property int riseMs: 600
    readonly property int titleDelayMs: 100
    readonly property var easeOut: Theme.easeOutCurve

    // ============================
    // Inputs
    // ============================
    property color textColor: Theme.textColor
    property color mutedColor: Theme.textMuted

    // ============================
    // Main logic
    // ============================
    implicitHeight: body.implicitHeight + root.paddingY * 2

    Column {
        id: body

        anchors.centerIn: parent
        width: parent.width - root.paddingX * 2
        spacing: root.spacing

        Icon {
            id: emptyIcon

            anchors.horizontalCenter: parent.horizontalCenter
            name: "wallpaper"
            size: root.iconSize
            color: root.mutedColor
            opacity: 0
            transform: Translate { id: iconShift; y: root.riseDistance }

            ParallelAnimation {
                running: true
                NumberAnimation { target: emptyIcon; property: "opacity"; from: 0; to: 1; duration: Theme.duration(root.riseMs); easing.type: Easing.BezierSpline; easing.bezierCurve: root.easeOut }
                NumberAnimation { target: iconShift; property: "y"; from: root.riseDistance; to: 0; duration: Theme.duration(root.riseMs); easing.type: Easing.BezierSpline; easing.bezierCurve: root.easeOut }
            }
        }

        Text {
            id: titleText

            anchors.horizontalCenter: parent.horizontalCenter
            text: Strings.t("sidebar.empty.title")
            color: root.textColor
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.DemiBold
            opacity: 0
            transform: Translate { id: titleShift; y: root.riseDistance }

            ParallelAnimation {
                running: true
                PauseAnimation { duration: Theme.duration(root.titleDelayMs) }
                NumberAnimation { target: titleText; property: "opacity"; from: 0; to: 1; duration: Theme.duration(root.riseMs); easing.type: Easing.BezierSpline; easing.bezierCurve: root.easeOut }
                NumberAnimation { target: titleShift; property: "y"; from: root.riseDistance; to: 0; duration: Theme.duration(root.riseMs); easing.type: Easing.BezierSpline; easing.bezierCurve: root.easeOut }
            }
        }
    }
}
