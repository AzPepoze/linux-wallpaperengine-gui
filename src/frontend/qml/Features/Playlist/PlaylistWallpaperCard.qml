pragma ComponentBehavior: Bound

import QtQuick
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

    readonly property bool highlighted: hover.hovered || root.selected
    readonly property bool previewIsRemote: root.preview.indexOf("http://") === 0 || root.preview.indexOf("https://") === 0
    readonly property bool previewIsGif: root.preview.toLowerCase().split(/[?#]/)[0].endsWith(".gif")
    readonly property bool animatePreview: root.previewIsGif || root.previewIsRemote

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

    CardHighlight {
        shown: root.highlighted
        ringColor: Theme.playlistHighlightBorder
        glowColor: Theme.playlistHighlight
        glowRadius: root.glowRadius
        radius: root.cardRadius
        ringWidth: root.frameBorderWidth
    }

    Rectangle {
        anchors.fill: parent
        radius: root.cardRadius
        color: Qt.rgba(0, 0, 0, 0.3)

        RoundedClip {
            anchors.fill: parent
            radius: root.cardRadius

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
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                animate: root.animatePreview
                cache: root.animatePreview
                sourceSize.width: root.cardSize
                sourceSize.height: root.cardSize
                opacity: previewImage.status === Image.Ready ? 1 : 0

                Behavior on opacity { EasedAnimation { duration: Theme.duration(root.animMs) } }
            }
        }

        CardHighlight {
            shown: root.highlighted
            ringColor: Theme.playlistHighlightBorder
            radius: root.cardRadius
            ringWidth: root.frameBorderWidth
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

        Behavior on color { EasedColorAnimation { duration: Theme.duration(root.animMs) } }
        Behavior on scale { EasedAnimation { duration: Theme.duration(root.animMs) } }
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
