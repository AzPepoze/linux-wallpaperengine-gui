import QtQuick
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string icon: ""
    property string image: ""
    property string title: ""
    property string description: ""
    readonly property int maxWidth: 520
    readonly property int padding: 12
    readonly property int bodySpacing: 14
    readonly property int circleSize: 84
    readonly property int iconSize: 42
    readonly property int imageSize: 84
    readonly property real imageOpacity: 0.7
    readonly property real titleSize: 22
    readonly property real descriptionSize: 16
    readonly property int actionsGap: 12
    readonly property int actionsTopMargin: 6

    // ============================
    // Main logic
    // ============================
    property alias actions: actionRow.data

    implicitWidth: root.maxWidth
    implicitHeight: body.implicitHeight + root.padding * 2

    Column {
        id: body

        x: root.padding
        y: root.padding
        width: Math.min(root.maxWidth, root.width) - root.padding * 2
        spacing: root.bodySpacing

        Rectangle {
            visible: root.image === "" && root.icon !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.circleSize
            height: root.circleSize
            radius: width / 2
            color: Theme.bgSurfaceHover

            Icon {
                anchors.centerIn: parent
                name: root.icon
                size: root.iconSize
                color: Theme.textMuted
            }
        }

        Image {
            visible: root.image !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            source: root.image
            sourceSize.width: root.imageSize
            sourceSize.height: root.imageSize
            width: root.imageSize
            height: root.imageSize
            fillMode: Image.PreserveAspectFit
            opacity: root.imageOpacity
        }

        Text {
            visible: root.title !== ""
            width: parent.width
            text: root.title
            color: Theme.textColor
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.Bold
        }

        Text {
            visible: root.description !== ""
            width: parent.width
            text: root.description
            color: Theme.textMuted
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
            font.pixelSize: root.descriptionSize
        }

        Flow {
            id: actionRow

            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: root.actionsTopMargin
            spacing: root.actionsGap
            layoutDirection: Qt.LeftToRight
        }
    }
}
