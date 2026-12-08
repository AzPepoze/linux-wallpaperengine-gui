pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

Item {
    id: card

    // ============================
    // Config
    // ============================
    property string itemId: ""
    property string itemTitle: ""
    property string previewSource: ""
    property bool inView: true
    property bool selected: false

    readonly property int cardSize: 170
    readonly property int cardRadius: 15
    readonly property int borderWidth: 3
    readonly property int imageRadius: 12
    readonly property int glowPadding: 15
    readonly property int animationDuration: 200
    readonly property var easeCurve: [0.4, 0, 0.2, 1, 1, 1]
    readonly property color selectedColor: "#007bff"
    readonly property color cardColor: Qt.rgba(66 / 255, 66 / 255, 66 / 255, 0.5)
    readonly property int tipPadding: 5
    readonly property int tipBorderWidth: 2
    readonly property int tipRadius: 10
    readonly property int tipInset: tipPadding + tipBorderWidth
    readonly property int appFontSize: Qt.application.font.pixelSize > 0 ? Qt.application.font.pixelSize : 14
    readonly property int tipFontSize: Math.round(appFontSize * 0.85)
    readonly property real tipWidthRatio: 0.9
    readonly property int tipHiddenBottom: -10
    readonly property int tipShownBottom: 10
    readonly property int hoverLift: 5
    readonly property var cssEaseCurve: [0.25, 0.1, 0.25, 1, 1, 1]
    readonly property bool hovered: hover.containsMouse

    signal activated()

    width: cardSize
    height: cardSize

    transform: Translate {
        y: card.hovered ? -card.hoverLift : 0

        Behavior on y {
            NumberAnimation {
                duration: card.animationDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    // ============================
    // Main logic
    // ============================
    Item {
        id: glow

        anchors.fill: parent
        anchors.margins: -card.glowPadding
        visible: card.selected
        layer.enabled: card.selected
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: card.selectedColor
            shadowBlur: 1.0
            blurMax: 15
            shadowOpacity: 1
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: card.glowPadding
            radius: card.cardRadius
            color: "transparent"
            border.width: card.borderWidth
            border.color: card.selectedColor
        }
    }

    Rectangle {
        id: face

        anchors.fill: parent
        radius: card.cardRadius
        color: card.cardColor
        border.width: card.borderWidth
        border.color: card.selected ? card.selectedColor : "transparent"

        Behavior on border.color {
            ColorAnimation {
                duration: card.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: card.easeCurve
            }
        }

        AnimatedImage {
            id: preview

            anchors.fill: parent
            anchors.margins: card.borderWidth
            source: card.inView ? card.previewSource : ""
            playing: card.inView && card.Window.window !== null && card.Window.window.visibility !== Window.Minimized
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize: Qt.size(card.cardSize, card.cardSize)

            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: previewMask
            }
        }

        Item {
            id: previewMask

            anchors.fill: preview
            layer.enabled: true
            visible: false

            Rectangle {
                anchors.fill: parent
                radius: card.imageRadius
                color: "white"
            }
        }

        Rectangle {
            id: tooltip

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: tipShown ? card.tipShownBottom : card.tipHiddenBottom
            width: Math.round(card.cardSize * card.tipWidthRatio)
            height: tipText.height + 2 * card.tipInset
            color: Qt.rgba(0, 0, 0, 0.87)
            radius: card.tipRadius
            border.width: card.tipBorderWidth
            border.color: card.selectedColor
            opacity: tipShown ? 1 : 0

            readonly property bool tipShown: card.hovered && card.itemTitle.length > 0

            Behavior on opacity {
                NumberAnimation {
                    duration: card.animationDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: card.cssEaseCurve
                }
            }

            Behavior on anchors.bottomMargin {
                NumberAnimation {
                    duration: card.animationDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: card.cssEaseCurve
                }
            }

            Text {
                id: tipText

                anchors.centerIn: parent
                width: parent.width - 2 * card.tipInset
                horizontalAlignment: Text.AlignHCenter
                text: card.itemTitle
                color: Qt.rgba(1, 1, 1, 0.87)
                font.pixelSize: card.tipFontSize
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: hover

            anchors.fill: parent
            hoverEnabled: true
            onClicked: card.activated()
        }
    }
}
