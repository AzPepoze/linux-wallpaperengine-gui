pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Button {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int playIconSize: 18

    // ============================
    // Inputs
    // ============================
    required property var controller

    // ============================
    // State
    // ============================
    readonly property bool playing: root.controller.isOpenPlaying

    // ============================
    // Helpers
    // ============================
    function label(key) {
        return root.controller.label(key);
    }

    // ============================
    // Main logic
    // ============================
    variant: "primary"
    enabled: root.playing || root.controller.canPlay
    onClicked: root.playing ? root.controller.stop() : root.controller.play()

    Icon {
        name: root.playing ? "stop" : "play_arrow"
        size: root.playIconSize
        color: Theme.btnPrimaryText
    }
    Text {
        text: root.label(root.playing ? "playlist.view.stop" : "playlist.view.play")
        color: Theme.btnPrimaryText
        font.family: Theme.fontFamily
        font.pixelSize: root.labelSize
        font.weight: Font.DemiBold
    }
}
