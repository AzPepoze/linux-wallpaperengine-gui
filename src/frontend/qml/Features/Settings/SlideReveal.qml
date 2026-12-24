import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================

    property bool shown: false
    readonly property int duration: Theme.duration(300)
    default property alias content: column.data

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    height: root.shown ? column.height : 0
    clip: true
    visible: height > 0

    Behavior on height {
        NumberAnimation {
            duration: root.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }
    }

    Column {
        id: column

        width: parent.width
        spacing: 16
    }
}
