import QtQuick
import Wpe.Controls
import Wpe.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property string reason: ""
    property string searchError: ""
    readonly property string steamIcon: "qrc:/workshop/steam.png"
    readonly property string title: "Steam is not running"
    readonly property string description: "The Workshop browser requires Steam to be running in the background to fetch wallpapers."
    readonly property int padding: 40
    readonly property int maxContentWidth: 520
    readonly property int noticeMaxWidth: 400
    readonly property int descriptionMaxWidth: 400
    readonly property int noticePaddingX: 16
    readonly property int noticePaddingY: 12
    readonly property int noticeBorderWidth: 1
    readonly property int noticeTextSize: 14
    readonly property real noticeLineHeight: 1.6
    readonly property int imageSize: 84
    readonly property real imageOpacity: 0.7
    readonly property int bodySpacing: 14
    readonly property int actionsGap: 12
    readonly property int actionsTopMargin: 6
    readonly property int titleSize: 22
    readonly property int descriptionSize: 16
    readonly property int cornerRadius: 20
    readonly property string noticeMessage: root.reason !== "" ? root.reason : root.searchError

    // ============================
    // Main logic
    // ============================
    signal launchRequested()
    signal retryRequested()

    color: Theme.bgSurface
    radius: root.cornerRadius

    Column {
        anchors.centerIn: parent
        width: Math.min(root.maxContentWidth, root.width - root.padding * 2)
        spacing: root.bodySpacing

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.imageSize
            height: root.imageSize
            source: root.steamIcon
            sourceSize.width: root.imageSize
            sourceSize.height: root.imageSize
            fillMode: Image.PreserveAspectFit
            opacity: root.imageOpacity
        }

        Text {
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
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.descriptionMaxWidth, parent.width)
            text: root.description
            color: Theme.textMuted
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
            font.pixelSize: root.descriptionSize
        }

        Rectangle {
            id: notice

            visible: root.noticeMessage !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.noticeMaxWidth, parent.width)
            height: noticeText.implicitHeight + root.noticePaddingY * 2
            radius: Theme.radiusMd
            color: Theme.errorBgTranslucent
            border.width: root.noticeBorderWidth
            border.color: Theme.errorColor

            Text {
                id: noticeText

                x: root.noticePaddingX
                y: root.noticePaddingY
                width: notice.width - root.noticePaddingX * 2
                text: "Error: " + root.noticeMessage
                color: Theme.errorColor
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
                font.pixelSize: root.noticeTextSize
                lineHeight: root.noticeLineHeight
                lineHeightMode: Text.ProportionalHeight
            }
        }

        Flow {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, parent.width)
            spacing: root.actionsGap
            topPadding: root.actionsTopMargin

            Button {
                variant: "primary"
                onClicked: root.launchRequested()

                Text {
                    text: "Launch Steam"
                    color: Theme.btnPrimaryText
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
            }

            Button {
                variant: "secondary"
                onClicked: root.retryRequested()

                Text {
                    text: "Retry Connection"
                    color: Theme.btnPrimaryText
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
