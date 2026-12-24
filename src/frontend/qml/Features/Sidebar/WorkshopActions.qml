import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings

Column {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int buttonGap: 8
    readonly property int marginBlock: 10
    readonly property string storeUrlPrefix: "steam://url/CommunityFilePage/"

    // ============================
    // Inputs
    // ============================
    required property var tokens
    required property var i18n
    required property var workshop
    required property string wallpaperId
    required property bool isWorkshop
    required property bool canSubscribe
    required property bool steamRunning
    property bool installed: false

    // ============================
    // State
    // ============================
    readonly property var status: root.workshop.stateFor(root.wallpaperId)
    readonly property bool isSubscribed: root.status.isSubscribed
    readonly property bool isDownloading: root.status.isDownloading
    readonly property bool needsSteam: !root.steamRunning
    readonly property string progressLabel: Strings.tr(root.i18n, "workshop.actions.downloading", {percent: root.status.percent})
    readonly property string cancelLabel: root.needsSteam ? "" : Strings.tr(root.i18n, "workshop.actions.cancelDownload")
    readonly property bool showDownloading: root.isSubscribed && root.isDownloading
    readonly property bool showUnsubscribe: !root.isDownloading && (root.isSubscribed || (root.needsSteam && root.installed))
    readonly property bool showSubscribe: !root.isSubscribed && (root.canSubscribe || root.isDownloading)
    readonly property bool showStateButton: root.showDownloading || root.showUnsubscribe || root.showSubscribe

    // ============================
    // Helpers
    // ============================
    // Steam has no call to stop one download: unsubscribing drops it.
    function cancelDownload() {
        if (!root.needsSteam)
            root.workshop.unsubscribe(root.wallpaperId);
    }

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : 0
    visible: root.isWorkshop
    spacing: root.buttonGap

    Item {
        width: 1
        height: root.marginBlock
    }

    WorkshopButton {
        tokens: root.tokens
        variant: "secondary"
        glyph: "storefront"
        label: Strings.tr(root.i18n, "workshop.actions.viewOnWorkshop")
        onClicked: Qt.openUrlExternally(root.storeUrlPrefix + root.wallpaperId)
    }

    Item {
        id: stateButtons

        width: parent.width
        height: root.showStateButton ? subscribeButton.height : 0
        visible: height > 0

        Behavior on height {
            EasedAnimation { duration: Theme.durationSlow }
        }

        WorkshopButton {
            id: downloadingButton

            anchors.top: parent.top
            opacity: root.showDownloading ? 1 : 0
            visible: opacity > 0
            tokens: root.tokens
            variant: "downloading"
            progress: true
            percent: root.status.percent
            label: root.progressLabel
            cancelLabel: root.cancelLabel
            onClicked: root.cancelDownload()

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationSlow }
            }
        }

        WorkshopButton {
            id: unsubscribeButton

            anchors.top: parent.top
            opacity: root.showUnsubscribe ? 1 : 0
            visible: opacity > 0
            tokens: root.tokens
            variant: root.needsSteam ? "muted" : "primary"
            glyph: "remove_shopping_cart"
            label: root.needsSteam ? Strings.tr(root.i18n, "workshop.actions.unsubscribeNeedsSteam") : Strings.tr(root.i18n, "workshop.actions.unsubscribe")
            onClicked: root.needsSteam ? ToastManager.show(Strings.tr(root.i18n, "workshop.actions.steamRequired"), "info") : root.workshop.unsubscribe(root.wallpaperId)

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationSlow }
            }
        }

        WorkshopButton {
            id: subscribeButton

            anchors.top: parent.top
            opacity: root.showSubscribe ? 1 : 0
            visible: opacity > 0
            tokens: root.tokens
            variant: root.isDownloading ? "downloading" : "primary"
            progress: root.isDownloading
            percent: root.status.percent
            glyph: root.isDownloading ? "" : "download"
            label: root.isDownloading ? root.progressLabel : Strings.tr(root.i18n, "workshop.actions.subscribe")
            cancelLabel: root.cancelLabel
            onClicked: root.isDownloading ? root.cancelDownload() : root.workshop.subscribe(root.wallpaperId)

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationSlow }
            }
        }
    }

    Item {
        width: 1
        height: root.marginBlock
    }
}
