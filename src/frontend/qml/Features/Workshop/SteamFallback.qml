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
    readonly property int buttonGap: 12
    readonly property url steamLogo: "qrc:/qt/qml/LwpeGui/Layout/icons/steam.svg"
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
        image: root.steamLogo
        title: root.title
        message: root.noticeMessage !== "" ? root.noticeMessage : root.description
        actions: Row {
            spacing: root.buttonGap

            Button {
                variant: "primary"
                text: "Launch Steam"
                onClicked: root.launchRequested()
            }

            Button {
                objectName: "steamRetryButton"

                variant: "secondary"
                text: "Retry Connection"
                onClicked: root.retryRequested()
            }
        }
    }
}
