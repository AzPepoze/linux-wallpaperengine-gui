import QtQuick
import QtQuick.Effects
import QtQuick.Controls
import LwpeGui.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property string icon: ""
    property string label: ""
    property string tooltip: ""
    property int count: 0
    property bool shown: true
    readonly property int tabHeight: 30
    readonly property int paddingLeft: 6
    readonly property int paddingRight: 12
    readonly property int rowGap: 8
    readonly property int chipSize: 22
    readonly property int iconSize: 16
    readonly property int labelSize: 14
    readonly property int badgeSize: 11
    readonly property int badgePaddingX: 6
    readonly property int badgePaddingY: 1
    readonly property color activeFill: Qt.rgba(1, 1, 1, 0.06)
    readonly property color chipIdleFill: Qt.rgba(1, 1, 1, 0.08)
    readonly property color badgeFill: Qt.rgba(1, 1, 1, 0.15)
    readonly property bool highlighted: root.shown || hover.hovered
    readonly property color contentColor: root.highlighted ? Theme.textColor : Theme.textMuted

    // ============================
    // Signals
    // ============================
    signal toggled()

    // ============================
    // Main logic
    // ============================
    height: root.tabHeight
    width: row.implicitWidth + root.paddingLeft + root.paddingRight
    radius: height / 2
    color: root.highlighted ? root.activeFill : "transparent"
    border.width: activeFocus ? 1 : 0
    border.color: Theme.btnPrimaryBg
    activeFocusOnTab: true
    ToolTip.visible: hover.hovered && root.tooltip !== ""
    ToolTip.text: root.tooltip

    Keys.onReturnPressed: root.toggled()
    Keys.onEnterPressed: root.toggled()
    Keys.onSpacePressed: root.toggled()

    Behavior on color {
        ColorAnimation {
            duration: Theme.durationBase
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }
    }

    HoverHandler {
        id: hover

        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.toggled()
    }

    Row {
        id: row

        x: root.paddingLeft
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.rowGap

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: root.chipSize
            height: root.chipSize
            radius: height / 2
            color: root.shown ? Theme.btnPrimaryBg : root.chipIdleFill
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Theme.shadowPrimary
                shadowBlur: 1
                blurMax: 6
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 2
                shadowOpacity: root.shown ? 1 : 0
            }

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durationBase
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }

            Icon {
                anchors.centerIn: parent
                name: root.icon
                size: root.iconSize
                color: root.shown ? Theme.colorWhite : root.contentColor

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.durationBase
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.bezierCurve
                    }
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: root.contentColor
            font.family: Theme.fontFamily
            font.pixelSize: root.labelSize
            font.weight: Font.DemiBold

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durationBase
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: badge.implicitWidth + root.badgePaddingX * 2
            height: badge.implicitHeight + root.badgePaddingY * 2
            radius: height / 2
            color: root.badgeFill

            Text {
                id: badge

                anchors.centerIn: parent
                text: root.count
                color: root.contentColor

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }
                font.family: Theme.fontFamily
                font.pixelSize: root.badgeSize
            }
        }
    }
}
