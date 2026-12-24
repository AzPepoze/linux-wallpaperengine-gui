pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import LwpeGui.Controls
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int listPadding: 10
    readonly property int cardPadding: 8
    readonly property int cardBorderWidth: 2
    readonly property int cardSpacing: 10
    readonly property int previewMarginBottom: 8
    readonly property int nameSize: 14
    readonly property real restingOpacity: 0.8
    readonly property int hoverLift: 2
    readonly property real enterScale: 0.8
    readonly property int dividerMargin: 8
    readonly property int dividerHeight: 1
    readonly property int fallbackStep: 150
    readonly property string noScreensTitle: Strings.tr(root.i18n, "display.noScreensTitle")
    readonly property string noScreensMessage: Strings.tr(root.i18n, "display.noScreensMessage")

    // ============================
    // Inputs
    // ============================
    required property var i18n
    required property var screens
    required property var wallpapers
    property string activeId: ""

    // ============================
    // Signals
    // ============================
    signal folderSelected(string folder)

    // ============================
    // Helpers
    // ============================
    function isUnifiedMode() {
        return root.screens.cloneMode || root.screens.spanMode;
    }

    function unifiedId() {
        if (root.activeId) {
            return root.activeId;
        }
        for (let i = 0; i < assignments.count; i++) {
            const wallpaper = assignments.itemAt(i).wallpaper;
            if (wallpaper) {
                return wallpaper;
            }
        }
        return "";
    }

    function shownIdFor(wallpaper) {
        return root.isUnifiedMode() ? root.unifiedId() : wallpaper;
    }

    function selectScreen(name, id) {
        root.screens.selectedScreen = name;
        root.folderSelected(id);
    }

    function scrollBy(angleDelta) {
        if (angleDelta === 0) {
            return;
        }
        const first = cards.itemAt(0);
        const step = (first ? first.width : root.fallbackStep) + root.cardSpacing;
        const direction = angleDelta < 0 ? 1 : -1;
        const maxX = Math.max(0, strip.contentWidth - strip.width);
        const baseX = stripScrollAnim.running ? stripScrollAnim.to : strip.contentX;
        const targetX = Math.min(maxX, Math.max(0, baseX + direction * step));
        stripScrollAnim.from = strip.contentX;
        stripScrollAnim.to = targetX;
        stripScrollAnim.restart();
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: root.screens.count > 0 ? column.implicitHeight : noScreensState.implicitHeight

    WallpaperIndex {
        id: wallpaperLookup

        wallpapers: root.wallpapers
    }

    Repeater {
        id: assignments

        model: root.screens

        Item {
            required property string wallpaper
            visible: false
        }
    }

    Column {
        id: column

        width: root.width
        visible: root.screens.count > 0

        Item {
            width: parent.width
            height: strip.height

            Flickable {
                id: strip

                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(row.width + 2 * root.listPadding, parent.width)
                height: row.height + 2 * root.listPadding
                contentWidth: row.width + 2 * root.listPadding
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                WheelHandler {
                    onWheel: (event) => root.scrollBy(event.angleDelta.y)
                }

                NumberAnimation {
                    id: stripScrollAnim

                    target: strip
                    property: "contentX"
                    duration: Theme.duration(200)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.42, 0, 0.58, 1, 1, 1]
                }

                Row {
                    id: row

                    x: root.listPadding
                    y: root.listPadding
                    spacing: root.cardSpacing

                    add: Transition {
                        ParallelAnimation {
                            EasedAnimation {
                                property: "scale"
                                from: root.enterScale
                                to: 1
                                duration: Theme.durationSlow
                            }
                            EasedAnimation {
                                property: "opacity"
                                from: 0
                                to: 1
                                duration: Theme.durationSlow
                            }
                        }
                    }

                    Repeater {
                        id: cards

                        model: root.screens

                        Item {
                            id: card

                            required property string name
                            required property string wallpaper
                            required property bool selected

                            readonly property string shownId: root.shownIdFor(card.wallpaper)

                            width: content.width + 2 * (root.cardPadding + root.cardBorderWidth)
                            height: content.height + 2 * (root.cardPadding + root.cardBorderWidth)
                            transformOrigin: Item.Center
                            opacity: card.selected || hover.hovered ? 1 : root.restingOpacity

                            Behavior on opacity {
                                EasedAnimation {
                                    duration: Theme.durationBase
                                }
                            }

                            transform: Translate {
                                y: hover.hovered ? -root.hoverLift : 0

                                Behavior on y {
                                    EasedAnimation {
                                        duration: Theme.durationBase
                                    }
                                }
                            }

                            HoverHandler {
                                id: hover
                            }

                            TapHandler {
                                onTapped: root.selectScreen(card.name, card.shownId)
                            }

                            Rectangle {
                                id: frame

                                anchors.fill: parent
                                radius: Theme.radiusLg
                                color: Theme.btnSecondaryBg
                                border.width: root.cardBorderWidth
                                border.color: card.selected ? Theme.btnPrimaryBg : "transparent"

                                Behavior on border.color {
                                    EasedColorAnimation { duration: Theme.durationBase }
                                }
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    shadowEnabled: true
                                    shadowColor: Theme.shadowSm.color
                                    shadowBlur: 1
                                    blurMax: Theme.shadowSm.blur
                                    shadowVerticalOffset: Theme.shadowSm.offsetY
                                    shadowOpacity: 1
                                }
                            }

                            Rectangle {
                                anchors.fill: frame
                                anchors.margins: -root.cardBorderWidth
                                radius: frame.radius + root.cardBorderWidth
                                color: "transparent"
                                border.width: root.cardBorderWidth
                                border.color: Theme.shadowPrimary
                                opacity: card.selected ? 1 : 0
                                visible: opacity > 0

                                Behavior on opacity {
                                    EasedAnimation { duration: Theme.durationBase }
                                }
                            }

                            Column {
                                id: content

                                x: root.cardPadding + root.cardBorderWidth
                                y: root.cardPadding + root.cardBorderWidth
                                spacing: root.previewMarginBottom

                                ScreenPreview {
                                    src: wallpaperLookup.previewFor(card.shownId)
                                    placeholder: Strings.tr(root.i18n, "display.noWallpaper")
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: card.name
                                    color: Theme.textColor
                                    font.family: Theme.fontFamily
                                    font.pixelSize: root.nameSize
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 0.5
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: root.dividerMargin * 2 + root.dividerHeight

            Rectangle {
                y: root.dividerMargin
                width: parent.width
                height: root.dividerHeight
                color: Theme.borderColor
            }
        }
    }

    StatusState {
        id: noScreensState

        anchors.centerIn: parent
        visible: root.screens.count === 0
        severity: "warn"
        title: root.noScreensTitle
        message: root.noScreensMessage
    }
}
