import QtQuick

Item {
    id: root

    // ============================
    // Config
    // ============================

    property bool shown: false
    readonly property int duration: 300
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
        }
    }

    Column {
        id: column

        width: parent.width
        spacing: 16
    }
}
