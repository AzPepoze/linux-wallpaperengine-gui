import QtQuick
import LwpeGui.Controls
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    required property var i18n
    property string searchError: ""
    readonly property string title: Strings.tr(root.i18n, "workshop.steamOffline.title")
    readonly property string description: Strings.tr(root.i18n, "workshop.steamOffline.description")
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
                text: Strings.tr(root.i18n, "workshop.steamOffline.launch")
                onClicked: root.launchRequested()
            }

            Button {
                objectName: "steamRetryButton"

                variant: "secondary"
                text: Strings.tr(root.i18n, "workshop.steamOffline.retry")
                onClicked: root.retryRequested()
            }
        }
    }
}
