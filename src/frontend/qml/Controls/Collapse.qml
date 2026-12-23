import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string title: ""
    property bool expanded: false
    readonly property int bottomMargin: 20
    readonly property int headerPaddingY: 12
    readonly property int headerPaddingYExpanded: 8
    readonly property int headerPaddingXExpanded: 6
    readonly property int headerIndent: 8
    readonly property int headerGap: 10
    readonly property int headerActionsGap: 8
    readonly property int headerActionsPadding: 10
    readonly property int chevronSize: 18
    readonly property real titleSize: 14
    readonly property int titleSpacing: 1
    readonly property int contentGap: 4
    readonly property int contentPaddingY: 8
    readonly property int separatorWidth: 1
    readonly property int bottomPadding: 12
    readonly property int slideDuration: 200
    readonly property real expandedTintAlpha: 0.15

    // ============================
    // Helpers
    // ============================
    function headerPaddingTop() {
        return root.expanded ? root.headerPaddingYExpanded : root.headerPaddingY
    }

    // ============================
    // Main logic
    // ============================
    readonly property real titleSpace: headerRow.width - headerRow.leftPadding - headerRow.rightPadding - root.chevronSize - headerActionRow.width - root.headerGap * 2

    property alias headerActions: headerActionRow.data
    property alias contentItems: contentColumn.data

    implicitWidth: 320
    implicitHeight: header.height + bodyClip.height + root.bottomPadding + root.separatorWidth + root.bottomMargin

    Rectangle {
        id: header

        x: 0
        y: 0
        width: root.width
        height: headerRow.implicitHeight + root.headerPaddingTop() * 2
        radius: Theme.radiusMd
        color: root.expanded ? Qt.alpha(Theme.primaryRawRgb, root.expandedTintAlpha) : "transparent"

        Behavior on height {
            NumberAnimation {
                duration: Theme.duration(root.slideDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }

        TapHandler {
            cursorShape: Qt.PointingHandCursor
            onTapped: root.expanded = !root.expanded
        }

        Row {
            id: headerRow

            leftPadding: root.expanded ? root.headerIndent : 0
            rightPadding: root.expanded ? root.headerPaddingXExpanded : 0
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            spacing: root.headerGap

            Behavior on leftPadding {
                EasedAnimation { duration: Theme.duration(root.slideDuration) }
            }

            Icon {
                name: root.expanded ? "expand_more" : "chevron_right"
                size: root.chevronSize
                color: Theme.collapseAccent
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: root.title.toUpperCase()
                width: Math.min(implicitWidth, root.titleSpace)
                elide: Text.ElideRight
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.titleSize
                font.weight: Font.Bold
                font.letterSpacing: root.titleSpacing
                anchors.verticalCenter: parent.verticalCenter
            }

            Row {
                id: headerActionRow

                spacing: root.headerActionsGap
                leftPadding: root.headerActionsPadding
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    Item {
        id: bodyClip

        y: header.height
        width: root.width
        height: root.expanded ? contentColumn.implicitHeight + root.contentPaddingY * 2 : 0
        clip: true

        Behavior on height {
            NumberAnimation {
                duration: Theme.duration(root.slideDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }

        Column {
            id: contentColumn

            x: 0
            y: root.contentPaddingY
            width: parent.width
            spacing: root.contentGap
        }
    }

    Rectangle {
        y: bodyClip.y + bodyClip.height + root.bottomPadding
        width: root.width
        height: root.separatorWidth
        color: Theme.borderColor
    }
}
