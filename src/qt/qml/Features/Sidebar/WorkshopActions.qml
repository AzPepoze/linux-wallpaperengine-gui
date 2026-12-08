import QtQuick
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

    // ============================
    // State
    // ============================
    readonly property var status: root.workshop.stateFor(root.wallpaperId)
    readonly property bool isSubscribed: root.status.isSubscribed
    readonly property bool isDownloading: root.status.isDownloading
    readonly property string progressLabel: Strings.tr(root.i18n, "workshop.actions.downloading", {percent: root.status.percent})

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

    WorkshopButton {
        visible: root.isSubscribed && root.isDownloading
        tokens: root.tokens
        variant: "downloading"
        progress: true
        percent: root.status.percent
        label: root.progressLabel
    }

    WorkshopButton {
        visible: root.isSubscribed && !root.isDownloading && root.steamRunning
        tokens: root.tokens
        variant: "primary"
        glyph: "remove_shopping_cart"
        label: Strings.tr(root.i18n, "workshop.actions.unsubscribe")
        onClicked: root.workshop.unsubscribe(root.wallpaperId)
    }

    WorkshopButton {
        visible: !root.isSubscribed && (root.canSubscribe || root.isDownloading)
        tokens: root.tokens
        variant: root.isDownloading ? "downloading" : "primary"
        progress: root.isDownloading
        percent: root.status.percent
        glyph: root.isDownloading ? "" : "download"
        label: root.isDownloading ? root.progressLabel : Strings.tr(root.i18n, "workshop.actions.subscribe")
        onClicked: root.workshop.subscribe(root.wallpaperId)
    }

    Item {
        width: 1
        height: root.marginBlock
    }
}
