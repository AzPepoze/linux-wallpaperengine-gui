import QtQuick
import LwpeGui.Controls

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string searchError: ""
    readonly property string title: "Steam is not running"
    readonly property string description: "The Workshop browser requires Steam to be running in the background to fetch wallpapers."
    readonly property int retryGap: 12
    readonly property string noticeMessage: root.searchError

    // ============================
    // Main logic
    // ============================
    signal launchRequested()
    signal retryRequested()

    StatusState {
        id: status

        anchors.centerIn: parent
        severity: root.noticeMessage !== "" ? "error" : "warn"
        title: root.title
        message: root.noticeMessage !== "" ? root.noticeMessage : root.description
        actionText: "Launch Steam"
        onActionTriggered: root.launchRequested()
    }

    Button {
        objectName: "steamRetryButton"

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: status.bottom
        anchors.topMargin: root.retryGap
        variant: "secondary"
        text: "Retry Connection"
        onClicked: root.retryRequested()
    }
}
