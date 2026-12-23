import QtQuick
import LwpeGui.Theme

Column {
    id: root

    // ============================
    // Config
    // ============================

    property string sectionId: ""
    property string title: ""
    readonly property int headerGap: 28
    readonly property int headerPaddingBottom: 8
    readonly property int titleSize: 26
    readonly property real titleSpacing: -0.51
    readonly property int contentSpacing: 16
    readonly property int enterDuration: Theme.duration(400)
    readonly property int enterOffset: 20
    default property alias content: body.data

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: root.headerGap
    opacity: 0
    transform: Translate { id: enterShift; y: root.enterOffset }

    Column {
        width: parent.width
        spacing: 0

        Text {
            width: parent.width
            text: root.title
            color: Theme.textColor
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.ExtraBold
            font.letterSpacing: root.titleSpacing
        }

        Item {
            width: 1
            height: root.headerPaddingBottom
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.borderColor
        }
    }

    Column {
        id: body

        width: parent.width
        spacing: root.contentSpacing
    }

    ParallelAnimation {
        running: true

        NumberAnimation {
            target: root
            property: "opacity"
            from: 0
            to: 1
            duration: root.enterDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }

        NumberAnimation {
            target: enterShift
            property: "y"
            from: root.enterOffset
            to: 0
            duration: root.enterDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }
    }
}
