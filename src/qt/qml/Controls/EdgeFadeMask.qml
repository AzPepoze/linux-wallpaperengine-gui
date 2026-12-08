import QtQuick
import QtQuick.Effects

Item {
    id: fade

    property Item source: null
    property bool maskEnabled: true
    property real fadeTopPx: 20
    property real fadeBottomRatio: 0.03
    readonly property real topStop: fade.source && fade.source.height > 0 ? Math.min(1, fade.fadeTopPx / fade.source.height) : 1
    readonly property real bottomStop: Math.max(fade.topStop, 1 - fade.fadeBottomRatio)

    Binding {
        target: fade.source ? fade.source.layer : null
        property: "enabled"
        value: fade.maskEnabled
    }

    Binding {
        target: fade.source ? fade.source.layer : null
        property: "effect"
        value: fade.effectComponent
    }

    Component {
        id: effectComponent

        MultiEffect {
            maskEnabled: true
            maskSource: mask
        }
    }

    Image {
        id: mask

        width: fade.source ? fade.source.width : 0
        height: fade.source ? fade.source.height : 0
        visible: true
        fillMode: Image.Stretch
        sourceSize.width: 1
        sourceSize.height: 256
        source: "data:image/svg+xml;base64,PHN2ZyB4bWxucz0naHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmcnIHdpZHRoPScxJyBoZWlnaHQ9JzEnPjxkZWZzPjxsaW5lYXJHcmFkaWVudCBpZD0nZycgeDE9JzAnIHkxPScwJyB4Mj0nMCcgeTI9JzEnPjxzdG9wIG9mZnNldD0nMCcgc3RvcC1jb2xvcj0nd2hpdGUnIHN0b3Atb3BhY2l0eT0nMCcvPjxzdG9wIG9mZnNldD0nMC4wNzUnIHN0b3AtY29sb3I9J3doaXRlJyBzdG9wLW9wYWNpdHk9JzEnLz48c3RvcCBvZmZzZXQ9JzAuOTUnIHN0b3AtY29sb3I9J3doaXRlJyBzdG9wLW9wYWNpdHk9JzEnLz48c3RvcCBvZmZzZXQ9JzEnIHN0b3AtY29sb3I9J3doaXRlJyBzdG9wLW9wYWNpdHk9JzAnLz48L2xpbmVhckdyYWRpZW50PjwvZGVmcz48cmVjdCB3aWR0aD0nMTAwJScgaGVpZ2h0PScxMDAlJyBmaWxsPSd1cmwoI2cpJy8+PC9zdmc+"
    }
}
