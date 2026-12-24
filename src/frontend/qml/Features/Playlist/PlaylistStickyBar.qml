pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import LwpeGui.Controls
import LwpeGui.Layout
import LwpeGui.Theme
import "ListSync.js" as ListSync

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int barHeight: 68
    readonly property int barMargin: 12
    readonly property int sidePadding: 12
    readonly property int contentGap: 14
    readonly property int showAbove: 60
    readonly property int hideBelow: 4
    readonly property int slideInMs: 380
    readonly property int slideOutMs: 280
    readonly property int fadeMs: 200
    readonly property int extension: 12
    readonly property int coverLimit: 10
    readonly property int coverSize: 46
    readonly property int coverRadius: 12
    readonly property int coverRingWidth: 2
    readonly property int coverOverlap: 12
    readonly property int coverSpread: 6
    readonly property int coverStep: root.coverSize + root.coverSpread
    readonly property int coverMoveMs: 280
    readonly property int coverLift: 3
    readonly property real coverHoverScale: 1.16
    readonly property int popMs: 420
    readonly property int popOffset: 26
    readonly property real popScale: 0.3
    readonly property int removeMs: 300
    readonly property int removeOffset: 22
    readonly property int gapMs: 250
    readonly property int labelGap: 7
    readonly property int labelPadding: 6
    readonly property int labelSize: 11
    readonly property int labelMaxWidth: 160
    readonly property real redOpacity: 0.72
    readonly property real highlightWeight: 0.12
    readonly property int bumpMs: 350
    readonly property real bumpScale: 1.2
    readonly property int nameMaxWidth: 220
    readonly property int nameSize: 14
    readonly property int countSize: 13
    readonly property int buttonIconSize: 18
    readonly property int moreGap: 8
    readonly property int moreWidth: 40
    readonly property int labelRadius: 6
    readonly property int iconSize: 18

    // ============================
    // Inputs
    // ============================
    required property var controller
    property bool shown: false
    property real scrolled: 0

    // ============================
    // Signals
    // ============================
    signal editRequested()
    signal wheeled(var event)

    // ============================
    // State
    // ============================
    property bool barOn: false
    property bool animateItems: true
    readonly property bool active: root.barOn && root.shown && !root.controller.playlists.configMissing
    readonly property color opaqueHighlight: Qt.rgba(Theme.playlistHighlightBorder.r, Theme.playlistHighlightBorder.g, Theme.playlistHighlightBorder.b, 1)
    readonly property color barColor: Qt.rgba(root.mixedColor.r, root.mixedColor.g, root.mixedColor.b, 1)
    readonly property color mixedColor: Theme.mix(Theme.bgApp, root.opaqueHighlight, root.highlightWeight)
    readonly property real coverAreaWidth: coverArea.width
    readonly property int coverTotal: root.controller.playlistItems.length
    readonly property int fitAllCount: Math.max(0, Math.min(root.coverLimit, Math.floor((root.coverAreaWidth + root.coverSpread) / root.coverStep)))
    readonly property int fitWithMoreCount: Math.max(0, Math.min(root.coverLimit, Math.floor((root.coverAreaWidth - root.moreWidth + root.coverSpread) / root.coverStep)))
    readonly property int shownCount: root.shownCountFor(root.coverTotal)
    readonly property int hiddenCount: root.coverTotal - root.shownCount
    readonly property int coverRest: -root.coverOverlap
    readonly property int coverSpreadGap: root.coverSpread

    // ============================
    // Helpers
    // ============================
    function label(key, params) {
        return root.controller.label(key, params);
    }

    function shownCountFor(total) {
        return total <= root.fitAllCount ? total : root.fitWithMoreCount;
    }

    // Counts from the list itself: hiddenCount may still hold the value from before this change.
    function syncCovers() {
        const items = root.controller.playlistItems;
        const hidden = items.length - root.shownCountFor(items.length);
        ListSync.sync(covers, items.slice(hidden), "path");
    }

    function removeAt(coverIndex) {
        root.controller.removeItem(root.hiddenCount + coverIndex);
    }

    function updateBar() {
        if (root.scrolled > root.showAbove)
            root.barOn = true;
        else if (root.scrolled < root.hideBelow)
            root.barOn = false;
    }

    // ============================
    // Main logic
    // ============================
    x: root.barMargin
    width: parent ? parent.width - 2 * root.barMargin : implicitWidth
    height: root.barHeight
    opacity: 0
    visible: root.opacity > 0

    states: [
        State {
            name: "shown"
            when: root.active

            PropertyChanges {
                target: root
                y: 0
                opacity: 1
            }
        },
        State {
            name: "hidden"
            when: !root.active

            PropertyChanges {
                target: root
                y: -(root.barHeight + root.extension)
                opacity: 0
            }
        }
    ]

    transitions: [
        Transition {
            to: "shown"

            ParallelAnimation {
                NumberAnimation {
                    property: "y"
                    duration: Theme.duration(root.slideInMs)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.springCurve
                }
                EasedAnimation {
                    property: "opacity"
                    duration: Theme.duration(root.fadeMs)
                }
            }
        },
        Transition {
            to: "hidden"

            ParallelAnimation {
                NumberAnimation {
                    property: "y"
                    duration: Theme.duration(root.slideOutMs)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
                EasedAnimation {
                    property: "opacity"
                    duration: Theme.duration(root.fadeMs)
                }
            }
        }
    ]

    onScrolledChanged: root.updateBar()

    WheelHandler {
        onWheel: (event) => root.wheeled(event)
    }

    Connections {
        target: root.controller

        function onPlaylistRevisionChanged() {
            root.syncCovers();
        }

        function onOpenNameChanged() {
            root.animateItems = false;
            root.syncCovers();
            Qt.callLater(() => root.animateItems = true);
        }
    }

    Component.onCompleted: root.syncCovers()

    onShownCountChanged: root.syncCovers()

    ListModel {
        id: covers
    }

    Rectangle {
        id: background

        x: 0
        y: -root.extension
        width: root.width
        height: root.height + root.extension
        radius: Theme.radiusXl
        color: root.barColor
        border.width: 1
        border.color: Theme.playlistHighlight

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.shadowMd.color
            shadowVerticalOffset: Theme.shadowMd.offsetY
            shadowBlur: 1
            blurMax: Theme.shadowMd.blur
        }
    }

    Rectangle {
        x: 0
        y: -root.extension
        width: root.width
        height: root.extension + Theme.radiusXl
        color: root.barColor
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root.sidePadding
        anchors.rightMargin: root.sidePadding
        spacing: root.contentGap

        ColumnLayout {
            Layout.fillWidth: false
            Layout.maximumWidth: root.nameMaxWidth
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: root.controller.nameText(root.controller.openName)
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.nameSize
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Text {
                id: countText

                Layout.fillWidth: true
                text: root.controller.statusText(root.controller.openName)
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.countSize
                elide: Text.ElideRight
                transformOrigin: Item.Left

                readonly property int count: root.controller.countOf(root.controller.openName)
                onCountChanged: countBump.restart()
            }

            SequentialAnimation {
                id: countBump

                ParallelAnimation {
                    NumberAnimation {
                        target: countText
                        property: "scale"
                        to: root.bumpScale
                        duration: Theme.duration(root.bumpMs / 2)
                    }
                    ColorAnimation {
                        target: countText
                        property: "color"
                        to: Theme.playlistHighlightBorder
                        duration: Theme.duration(root.bumpMs / 2)
                    }
                }
                ParallelAnimation {
                    NumberAnimation {
                        target: countText
                        property: "scale"
                        to: 1
                        duration: Theme.duration(root.bumpMs / 2)
                    }
                    ColorAnimation {
                        target: countText
                        property: "color"
                        to: Theme.textMuted
                        duration: Theme.duration(root.bumpMs / 2)
                    }
                }
            }
        }

        Item {
            id: coverArea

            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.controller.playlistItems.length === 0 && !root.controller.isRandom
                text: root.label("playlist.view.nothingPicked")
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.countSize
            }

            Item {
                id: coverHoverArea

                anchors.verticalCenter: parent.verticalCenter
                width: coverList.contentWidth
                height: root.coverSize

                HoverHandler {
                    id: coverSpreadHover
                }

                ListView {
                    id: coverList

                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: coverArea.width
                    height: root.coverSize
                    orientation: ListView.Horizontal
                    interactive: false
                    clip: false
                    model: covers
                    spacing: coverSpreadHover.hovered ? root.coverSpreadGap : root.coverRest

                    Behavior on spacing {
                        NumberAnimation {
                            duration: Theme.duration(root.coverMoveMs)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.bezierCurve
                        }
                    }

                    add: Transition {
                        enabled: root.animateItems

                        NumberAnimation {
                            property: "y"
                            from: root.popOffset
                            to: 0
                            duration: Theme.duration(root.popMs)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.springCurve
                        }
                        NumberAnimation {
                            property: "scale"
                            from: root.popScale
                            to: 1
                            duration: Theme.duration(root.popMs)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.springCurve
                        }
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.duration(root.popMs)
                        }
                    }

                    remove: Transition {
                        enabled: root.animateItems

                        EasedAnimation {
                            property: "y"
                            to: -root.removeOffset
                            duration: Theme.duration(root.removeMs)
                        }
                        EasedAnimation {
                            property: "scale"
                            to: root.popScale
                            duration: Theme.duration(root.removeMs)
                        }
                        EasedAnimation {
                            property: "opacity"
                            to: 0
                            duration: Theme.duration(root.removeMs)
                        }
                    }

                    displaced: Transition {
                        enabled: root.animateItems

                        EasedAnimation {
                            property: "x"
                            duration: Theme.duration(root.gapMs)
                        }
                        EasedAnimation {
                            property: "y"
                            to: 0
                            duration: Theme.duration(root.gapMs)
                        }
                        EasedAnimation {
                            property: "scale"
                            to: 1
                            duration: Theme.duration(root.gapMs)
                        }
                        EasedAnimation {
                            property: "opacity"
                            to: 1
                            duration: Theme.duration(root.gapMs)
                        }
                    }

                    move: Transition {
                        enabled: root.animateItems

                        EasedAnimation {
                            property: "x"
                            duration: Theme.duration(root.gapMs)
                        }
                        EasedAnimation {
                            property: "y"
                            to: 0
                            duration: Theme.duration(root.gapMs)
                        }
                        EasedAnimation {
                            property: "scale"
                            to: 1
                            duration: Theme.duration(root.gapMs)
                        }
                        EasedAnimation {
                            property: "opacity"
                            to: 1
                            duration: Theme.duration(root.gapMs)
                        }
                    }

                    delegate: Item {
                        id: slot

                        required property string path
                        required property int index

                        width: root.coverSize
                        height: root.coverSize
                        z: coverHover.hovered ? 1 : 0

                        Item {
                            id: cover

                            width: root.coverSize
                            height: root.coverSize
                            y: coverHover.hovered ? -root.coverLift : 0
                            scale: coverHover.hovered ? root.coverHoverScale : 1

                            Behavior on y {
                                NumberAnimation {
                                    duration: Theme.duration(root.coverMoveMs)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Theme.springCurve
                                }
                            }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: Theme.duration(root.coverMoveMs)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Theme.springCurve
                                }
                            }

                            HoverHandler {
                                id: coverHover

                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                onTapped: root.removeAt(slot.index)
                            }

                            PlaylistCover {
                                anchors.fill: parent
                                anchors.margins: root.coverRingWidth
                                radius: root.coverRadius
                                source: root.controller.previewFor(slot.path)
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: root.coverRadius
                                color: Theme.errorBg
                                opacity: coverHover.hovered ? root.redOpacity : 0

                                Behavior on opacity {
                                    EasedAnimation {
                                        duration: Theme.duration(root.fadeMs)
                                    }
                                }
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: root.iconSize
                                color: Theme.colorWhite
                                opacity: coverHover.hovered ? 1 : 0

                                Behavior on opacity {
                                    EasedAnimation {
                                        duration: Theme.duration(root.fadeMs)
                                    }
                                }
                            }

                            Rectangle {
                                id: coverRing

                                anchors.fill: parent
                                radius: root.coverRadius
                                color: "transparent"
                                border.width: root.coverRingWidth
                                border.color: root.barColor
                            }

                            Rectangle {
                                id: titleLabel

                                anchors.top: parent.bottom
                                anchors.topMargin: root.labelGap
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.min(root.labelMaxWidth, titleText.implicitWidth + 2 * root.labelPadding)
                                height: titleText.implicitHeight + root.labelPadding
                                radius: root.labelRadius
                                color: Theme.colorBlack
                                opacity: coverHover.hovered ? 1 : 0
                                visible: opacity > 0

                                Behavior on opacity {
                                    EasedAnimation {
                                        duration: Theme.duration(root.fadeMs)
                                    }
                                }

                                Text {
                                    id: titleText

                                    anchors.centerIn: parent
                                    width: parent.width - 2 * root.labelPadding
                                    text: root.controller.titleFor(slot.path)
                                    color: Theme.colorWhite
                                    font.family: Theme.fontFamily
                                    font.pixelSize: root.labelSize
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            Text {
                id: moreText

                x: coverList.contentWidth + root.moreGap
                anchors.verticalCenter: parent.verticalCenter
                visible: root.hiddenCount > 0
                text: "+" + root.hiddenCount
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.countSize
                font.weight: Font.DemiBold
            }
        }

        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: root.contentGap / 2

            PlaylistPlayButton {
                controller: root.controller
            }

            Button {
                id: editButton

                variant: "secondary"
                onClicked: root.editRequested()

                Icon {
                    name: "edit"
                    size: root.buttonIconSize
                    color: Theme.btnPrimaryText
                }
                Text {
                    text: root.label("playlist.view.edit")
                    color: Theme.btnPrimaryText
                    font.family: Theme.fontFamily
                    font.pixelSize: root.countSize + 1
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
