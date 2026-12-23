import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property string title: ""
    property bool showRefresh: false
    property bool fillLeft: false
    readonly property int paddingX: 15
    readonly property int paddingY: 10
    readonly property int itemGap: 10
    readonly property int refreshPadding: 5
    readonly property int refreshIconSize: 20
    readonly property int titleSize: 14
    readonly property int cornerRadius: 20

    // ============================
    // Helpers
    // ============================
    readonly property int contentHeight: Math.max(leftRow.height, centerRow.height, rightRow.height)

    // ============================
    // Main logic
    // ============================
    signal refreshRequested()

    property alias leftItems: leftRow.data
    property alias centerItems: centerRow.data
    property alias rightItems: rightRow.data

    color: Theme.topBarBg
    radius: root.cornerRadius
    implicitHeight: root.contentHeight + root.paddingY * 2

    Row {
        id: leftRow

        anchors.left: parent.left
        anchors.leftMargin: root.paddingX
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.itemGap

        Text {
            visible: root.title !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.Medium
        }
    }

    Row {
        id: centerRow

        anchors.centerIn: parent
        spacing: root.itemGap
    }

    Row {
        id: rightRow

        anchors.right: parent.right
        anchors.rightMargin: root.paddingX
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.itemGap

        Item {
            id: refreshButton

            visible: root.showRefresh
            width: refreshIcon.width + root.refreshPadding * 2
            height: width
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: refreshHover.hovered ? Theme.bgSurfaceHover : "transparent"

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }
            }

            Icon {
                id: refreshIcon

                anchors.centerIn: parent
                name: "refresh"
                size: root.refreshIconSize
                color: refreshHover.hovered ? Theme.btnPrimaryBg : Theme.textMuted

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }
            }

            HoverHandler {
                id: refreshHover
            }

            TapHandler {
                onTapped: root.refreshRequested()
            }
        }
    }
}
