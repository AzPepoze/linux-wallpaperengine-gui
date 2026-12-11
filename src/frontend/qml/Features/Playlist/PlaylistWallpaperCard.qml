pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import LwpeGui.Controls
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int cardSize: 140
    readonly property int cardRadius: 12
    readonly property int frameBorderWidth: 3
    readonly property int hoverLift: 5
    readonly property int titleMargin: 5
    readonly property int titleBorderWidth: 2
    readonly property int titleRadius: 10
    readonly property real titleWidthRatio: 0.9
    readonly property int titleInsetRest: -10
    readonly property int titleInsetHover: 10
    readonly property int titleLabelSize: 13
    readonly property int removeSize: 24
    readonly property int removeInset: 4
    readonly property real removeHoverScale: 1.1
    readonly property int glowRadius: 15
    readonly property int iconSize: 16
    readonly property int animMs: 200

    // ============================
    // Inputs
    // ============================
    property string title: ""
    property string preview: ""
    property bool selected: false
    property bool previewIsThumb: false
    required property string poster
    required property string strip
    required property int stripFrameWidth
    required property int stripFrameHeight
    required property int stripFrameCount
    required property int stripFrameDurationMs
    required property int stripLoopCount

    // ============================
    // Signals
    // ============================
    signal activated()
    signal removeRequested()

    // ============================
    // Main logic
    // ============================
    width: root.cardSize
    height: root.cardSize
    transform: Translate {
        y: hover.hovered ? -root.hoverLift : 0

        Behavior on y {
            EasedAnimation {
                duration: Theme.duration(root.animMs)
            }
        }
    }

    HoverHandler {
        id: hover
    }

    Rectangle {
        id: frame

        anchors.fill: parent
        radius: root.cardRadius
        color: Qt.rgba(0, 0, 0, 0.3)
        clip: true
        border.width: root.frameBorderWidth
        border.color: hover.hovered || root.selected ? Theme.playlistHighlightBorder : "transparent"
        layer.enabled: hover.hovered || root.selected
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.playlistHighlight
            shadowBlur: 1
            blurMax: root.glowRadius
            shadowOpacity: 1
        }

        LoadingSkeleton {
            objectName: "cardSkeleton"

            anchors.fill: parent
            radius: root.cardRadius
            visible: root.preview.length > 0 && previewImage.status !== Image.Ready && previewImage.status !== Image.Error
        }

        AnimatedPreviewImage {
            id: previewImage

            anchors.fill: parent
            source: root.preview
            posterSource: root.poster
            stripSource: root.strip
            stripFrameWidth: root.stripFrameWidth
            stripFrameHeight: root.stripFrameHeight
            stripFrameCount: root.stripFrameCount
            stripFrameDurationMs: root.stripFrameDurationMs
            stripLoops: root.stripLoopCount
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            animate: root.previewIsThumb
            cache: root.previewIsThumb
            sourceSize.width: root.cardSize - 2 * root.frameBorderWidth
            sourceSize.height: root.cardSize - 2 * root.frameBorderWidth
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.activated()
        }

        Rectangle {
            id: titleBox

            width: parent.width * root.titleWidthRatio
            height: titleLabel.implicitHeight + 2 * root.titleMargin + 2 * root.titleBorderWidth
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: hover.hovered ? root.titleInsetHover : root.titleInsetRest
            opacity: hover.hovered ? 1 : 0
            radius: root.titleRadius
            color: Theme.textInverse
            border.width: root.titleBorderWidth
            border.color: Theme.playlistHighlightBorder

            Behavior on anchors.bottomMargin {
                EasedAnimation {
                    duration: Theme.duration(root.animMs)
                }
            }

            Behavior on opacity {
                EasedAnimation {
                    duration: Theme.duration(root.animMs)
                }
            }

            Text {
                id: titleLabel

                anchors.fill: parent
                anchors.margins: root.titleMargin + root.titleBorderWidth
                text: root.title
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.titleLabelSize
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
        }
    }

    Rectangle {
        id: removeButton

        width: root.removeSize
        height: root.removeSize
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: root.removeInset
        radius: height / 2
        color: removeArea.containsMouse ? Theme.errorBg : Theme.badgeBg
        opacity: hover.hovered || removeArea.containsMouse ? 1 : 0
        scale: removeArea.containsMouse ? root.removeHoverScale : 1

        Behavior on opacity {
            EasedAnimation {
                duration: Theme.duration(root.animMs)
            }
        }

        Icon {
            anchors.centerIn: parent
            name: "close"
            size: root.iconSize
            color: Theme.textColor
        }

        MouseArea {
            id: removeArea

            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.removeRequested()
        }
    }
}
