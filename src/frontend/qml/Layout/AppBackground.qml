import QtQuick
import QtQuick.Effects
import Wpe.Controls
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int blurMax: 32

    // ============================
    // State
    // ============================
    property string source: ""
    property string settledSource: ""
    property int fadeGeneration: 0
    property int activeFadeGeneration: -1

    // ============================
    // Helpers
    // ============================
    function showSource() {
        const target = root.source
        if (!fade.running && target === root.settledSource && under.opacity >= 1) {
            over.source = target
            over.opacity = 0
            return
        }
        if (target === String(over.source) && (fade.running || over.status === Image.Loading || target === root.settledSource))
            return
        root.fadeGeneration += 1
        if (fade.running) {
            fade.stop()
            root.promoteOver()
        }
        over.source = target
        over.opacity = 0
        root.maybeFade()
    }

    function promoteOver() {
        under.source = over.source
        under.opacity = over.opacity
        over.opacity = 0
        root.settledSource = String(over.source)
    }

    // Only fade once the new image is ready, so the old one never flashes to empty.
    function maybeFade() {
        if (fade.running)
            return
        if (String(over.source) === String(root.settledSource))
            return
        if (over.status === Image.Error) {
            over.source = root.settledSource
            over.opacity = 0
            return
        }
        if (root.source === "" || over.status === Image.Ready)
            root.startFade()
    }

    function startFade() {
        fadeOver.from = over.opacity
        fadeOver.to = root.source === "" ? 0 : 1
        fadeUnder.from = under.opacity
        fadeUnder.to = 0
        root.activeFadeGeneration = root.fadeGeneration
        fade.restart()
    }

    function settleOver() {
        under.source = over.source
        under.opacity = 1
        over.opacity = 0
        root.settledSource = String(over.source)
    }

    // ============================
    // Main logic
    // ============================
    clip: true
    onSourceChanged: root.showSource()
    Component.onCompleted: root.showSource()

    Item {
        id: layers

        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            blurEnabled: !Theme.performanceMode
            blur: 1.0
            blurMax: root.blurMax
        }

        Image {
            id: under

            objectName: "appBackgroundUnder"
            anchors.fill: parent
            sourceSize.width: width
            sourceSize.height: height
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: 1
        }

        Image {
            id: over

            objectName: "appBackgroundOver"
            anchors.fill: parent
            sourceSize.width: width
            sourceSize.height: height
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: 0
            onStatusChanged: root.maybeFade()
        }
    }

    ParallelAnimation {
        id: fade

        EasedAnimation {
            id: fadeOver

            target: over
            property: "opacity"
            duration: Theme.durationBackdrop
        }
        EasedAnimation {
            id: fadeUnder

            target: under
            property: "opacity"
            duration: Theme.durationBackdrop
        }
        onFinished: {
            if (root.activeFadeGeneration === root.fadeGeneration)
                root.settleOver()
        }
    }
}
