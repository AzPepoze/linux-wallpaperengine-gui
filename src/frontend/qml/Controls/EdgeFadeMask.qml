pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

Item {
    id: fade

    property Item source: null
    property bool maskEnabled: true
    property real fadeTopPx: 20
    property real fadeBottomRatio: 0.03

    readonly property real topStop: fade.source && fade.source.height > 0 ? Math.min(1, fade.fadeTopPx / fade.source.height) : 1
    readonly property real bottomStop: Math.max(fade.topStop, Math.min(1, 1 - fade.fadeBottomRatio))
    readonly property bool effectActive: fade.maskEnabled && fade.source !== null

    Binding {
        target: fade.source ? fade.source.layer : null
        property: "enabled"
        value: fade.maskEnabled
    }

    Binding {
        target: fade.source ? fade.source.layer : null
        property: "effect"
        value: fade.maskEnabled ? effectComponent : null
    }

    // The mask must live in the scene, layered, so MultiEffect can sample it; hidden like any effect source.
    Rectangle {
        id: maskShape

        visible: false
        layer.enabled: true
        width: fade.source ? fade.source.width : 0
        height: fade.source ? fade.source.height : 0
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: fade.topStop; color: "white" }
            GradientStop { position: fade.bottomStop; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    Component {
        id: effectComponent

        MultiEffect {
            maskEnabled: true
            maskSource: maskShape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }
}
