import QtQuick
import QtQuick.Controls
import Wpe.Controls
import Wpe.Theme

Popup {
    id: root

    // ============================
    // Config
    // ============================
    property var problems: []
    readonly property int dialogWidth: 520
    readonly property int boxPadding: 20
    readonly property int itemGap: 10
    readonly property int closeSize: 28
    readonly property int closeIconSize: 16
    readonly property real titleSize: 18
    readonly property real messageSize: 14
    readonly property int radius: Theme.radiusLg

    // ============================
    // Helpers
    // ============================
    readonly property var messages: root.problems.map(problem => problem.message)

    // ============================
    // Main logic
    // ============================
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: root.dialogWidth
    modal: true
    dim: true
    padding: 0
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Overlay.modal: Rectangle {
        color: Theme.bgOverlay
    }

    background: Rectangle {
        color: Theme.bgModal
        radius: root.radius
        border.width: 1
        border.color: Theme.borderColor
    }

    contentItem: Column {
        id: body

        padding: root.boxPadding
        spacing: root.itemGap
        width: root.dialogWidth

        Row {
            width: parent.width - root.boxPadding * 2
            spacing: root.itemGap

            Text {
                width: parent.width - root.closeSize - root.itemGap
                text: Strings.t("tray.menu.problems")
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.titleSize
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
            }

            Rectangle {
                id: closeButton

                width: root.closeSize
                height: root.closeSize
                radius: width / 2
                color: closeHover.hovered ? Theme.bgSurfaceHover : "transparent"

                Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: root.closeIconSize
                }

                HoverHandler {
                    id: closeHover
                }

                TapHandler {
                    onTapped: root.close()
                }
            }
        }

        Repeater {
            model: root.messages

            delegate: Text {
                required property string modelData

                width: body.width - root.boxPadding * 2
                text: modelData
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.messageSize
                wrapMode: Text.WordWrap
            }
        }
    }
}
