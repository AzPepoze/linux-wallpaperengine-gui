import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import LwpeGui.Controls
import LwpeGui.Theme

T.Button {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int buttonHeight: 40
    readonly property int buttonRadius: 25
    readonly property int iconSize: 18
    readonly property int contentGap: 8
    readonly property real labelSize: 16
    readonly property real hoverBrightness: 1.2
    readonly property int glowWidth: 4
    readonly property real glowOpacity: 0.8
    readonly property real shimmerOpacity: 0.2
    readonly property int shimmerDuration: Theme.duration(1500)
    readonly property int fillDuration: Theme.duration(400)
    readonly property int colorDuration: Theme.duration(Theme.durationBase)
    readonly property real secondaryFillAlpha: 0.08
    readonly property real secondaryHoverAlpha: 0.15
    readonly property real secondaryBorderAlpha: 0.2
    readonly property real mutedFillAlpha: 0.08
    readonly property real mutedTextAlpha: 0.45
    readonly property color glowColor: Theme.colorWhite

    // ============================
    // Inputs
    // ============================
    required property var tokens
    property string variant: "primary"
    property string glyph: ""
    property string label: ""
    // Shown instead of the progress while a running download is hovered.
    property string cancelLabel: ""
    property bool progress: false
    property real percent: 0

    // ============================
    // State
    // ============================
    readonly property bool secondary: root.variant === "secondary"
    readonly property bool downloading: root.variant === "downloading"
    readonly property bool muted: root.variant === "muted"
    readonly property bool cancelShown: root.downloading && root.hovered && root.cancelLabel !== ""
    readonly property color textColor: root.muted ? root.textAlpha(root.mutedTextAlpha) : (root.secondary ? root.tokens.text : root.tokens.btnText)

    // ============================
    // Helpers
    // ============================
    function textAlpha(factor) {
        const base = Qt.color(root.tokens.text)
        return Qt.alpha(base, base.a * factor)
    }

    function fillColor() {
        if (root.muted)
            return root.textAlpha(root.mutedFillAlpha)
        if (root.downloading)
            return root.tokens.btnSecondaryBg
        if (root.secondary)
            return root.textAlpha(root.hovered ? root.secondaryHoverAlpha : root.secondaryFillAlpha)
        return root.hovered ? Qt.lighter(root.tokens.btnPrimaryBg, root.hoverBrightness) : root.tokens.btnPrimaryBg
    }

    function borderColor() {
        if (root.secondary)
            return root.hovered ? root.tokens.btnPrimaryBg : root.textAlpha(root.secondaryBorderAlpha)
        return "transparent"
    }

    // ============================
    // Main logic
    // ============================
    component ProgressLabel: Text {
        x: (body.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        font: root.font
    }

    width: parent ? parent.width : 0
    height: root.buttonHeight
    font.family: Theme.fontFamily
    font.pixelSize: root.labelSize
    font.weight: Font.Bold

    HoverHandler {
        cursorShape: root.muted ? Qt.ForbiddenCursor : Qt.PointingHandCursor
    }

    contentItem: Item {
        visible: !root.progress
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight

        Row {
            id: row

            anchors.centerIn: parent
            spacing: root.contentGap

            SidebarIcon {
                visible: root.glyph !== ""
                glyph: root.glyph
                size: root.iconSize
                iconColor: root.textColor

                Behavior on iconColor {
                    EasedColorAnimation { duration: root.colorDuration }
                }
            }

            Text {
                text: root.label
                font: root.font
                color: root.textColor

                Behavior on color {
                    EasedColorAnimation { duration: root.colorDuration }
                }
            }
        }
    }

    background: Rectangle {
        id: body

        radius: root.buttonRadius
        color: root.fillColor()
        border.width: root.secondary ? 1 : 0
        border.color: root.borderColor()

        Behavior on color {
            EasedColorAnimation { duration: root.colorDuration }
        }

        Behavior on border.color {
            EasedColorAnimation { duration: root.colorDuration }
        }

        Item {
            id: progressLayer

            anchors.fill: parent
            visible: root.progress
            layer.enabled: root.progress
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: progressMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            Rectangle {
                id: fill

                visible: root.progress
                height: body.height
                width: body.width * root.percent / 100
                color: root.tokens.btnPrimaryBg

                Behavior on width {
                    NumberAnimation {
                        duration: root.fillDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.1, 0.7, 1, 0.1, 1, 1]
                    }
                }

                Rectangle {
                    width: root.glowWidth
                    height: parent.height
                    x: parent.width - width
                    color: root.glowColor
                    opacity: root.glowOpacity
                }
            }

            Rectangle {
                id: shimmer

                visible: root.progress
                width: body.width
                height: body.height
                x: -width

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, root.shimmerOpacity) }
                    GradientStop { position: 1; color: "transparent" }
                }

                NumberAnimation on x {
                    running: root.progress && root.shimmerDuration > 0
                    loops: Animation.Infinite
                    from: -shimmer.width
                    to: body.width
                    duration: root.shimmerDuration
                }
            }

            // The label twice, each half in the color that reads on its side of the fill's edge.
            Item {
                width: fill.width
                height: body.height
                clip: true

                ProgressLabel {
                    color: root.tokens.btnText
                }
            }

            Item {
                x: fill.width
                width: body.width - fill.width
                height: body.height
                clip: true

                ProgressLabel {
                    x: (body.width - width) / 2 - fill.width
                    color: root.tokens.text
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.errorBg
                opacity: root.cancelShown ? 1 : 0
                visible: opacity > 0

                Behavior on opacity {
                    EasedAnimation { duration: root.colorDuration }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: root.contentGap

                    SidebarIcon {
                        glyph: "close"
                        size: root.iconSize
                        iconColor: Theme.colorWhite
                    }

                    Text {
                        text: root.cancelLabel
                        font: root.font
                        color: Theme.colorWhite
                    }
                }
            }
        }

        Rectangle {
            id: progressMask

            anchors.fill: parent
            visible: false
            layer.enabled: true
            radius: root.buttonRadius
            color: "white"
        }
    }
}
