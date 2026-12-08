import QtQuick
import Wpe.Theme
import "SettingsSchema.js" as Schema

Item {
    id: root

    // ============================
    // Config
    // ============================

    required property var store
    required property var i18n
    required property var desktop
    property bool active: true
    property string appVersion: "..."
    property var detectedPaths: Schema.emptyDetectedPaths
    readonly property int enterDelay: 200
    readonly property int transitionDuration: 200
    readonly property real hiddenScale: 0.99

    // ============================
    // Helpers
    // ============================

    signal actionRequested(string action, var payload)

    function tr(key) {
        void root.i18n.revision
        return root.i18n.t(key)
    }

    // ============================
    // Main logic
    // ============================

    state: "hidden"
    states: [
        State {
            name: "shown"

            PropertyChanges {
                target: root
                opacity: 1
                scale: 1
            }
        },
        State {
            name: "hidden"

            PropertyChanges {
                target: root
                opacity: 0
                scale: root.hiddenScale
            }
        }
    ]
    transitions: [
        Transition {
            to: "shown"

            SequentialAnimation {
                PauseAnimation {
                    duration: Theme.duration(root.enterDelay)
                }

                NumberAnimation {
                    properties: "opacity,scale"
                    duration: Theme.duration(root.transitionDuration)
                }
            }
        },
        Transition {
            to: "hidden"

            NumberAnimation {
                properties: "opacity,scale"
                duration: Theme.duration(root.transitionDuration)
            }
        }
    ]

    onActiveChanged: root.state = root.active ? "shown" : "hidden"
    Component.onCompleted: root.state = root.active ? "shown" : "hidden"

    Settings {
        anchors.fill: parent
        anchors.margins: Schema.pageMargin
        store: root.store
        i18n: root.i18n
        tr: root.tr
        desktop: root.desktop
        appVersion: root.appVersion
        detectedPaths: root.detectedPaths
        onActionRequested: (action, payload) => root.actionRequested(action, payload)
    }
}
