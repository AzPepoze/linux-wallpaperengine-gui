import QtQuick
import LwpeGui.Theme

Row {
    id: root

    // ============================
    // Config
    // ============================
    property string code: ""
    readonly property int gap: 8
    readonly property int codePaddingX: 8
    readonly property int codePaddingY: 4
    readonly property int codeRadius: 8
    readonly property real codeSize: 14
    readonly property int copyPadding: 4
    readonly property int copyRadius: 8
    readonly property int copyIconSize: 14

    // ============================
    // Helpers
    // ============================
    function copyToClipboard() {
        clipboard.text = root.code
        clipboard.selectAll()
        clipboard.copy()
    }

    // ============================
    // Main logic
    // ============================
    signal copied()

    spacing: root.gap

    Rectangle {
        width: codeText.implicitWidth + root.codePaddingX * 2
        height: codeText.implicitHeight + root.codePaddingY * 2
        radius: root.codeRadius
        color: Theme.bgApp
        anchors.verticalCenter: parent.verticalCenter

        Text {
            id: codeText

            anchors.centerIn: parent
            text: root.code
            color: Theme.textColor
            font.family: Theme.fontFamilyMono
            font.pixelSize: root.codeSize
        }
    }

    Rectangle {
        width: root.copyIconSize + root.copyPadding * 2
        height: width
        radius: root.copyRadius
        anchors.verticalCenter: parent.verticalCenter
        color: copyArea.containsMouse ? Theme.bgSurfaceHover : "transparent"

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        Icon {
            anchors.centerIn: parent
            name: "content_copy"
            size: root.copyIconSize
            color: copyArea.containsMouse ? Theme.textColor : Theme.textMuted

            Behavior on color {
                EasedColorAnimation { duration: Theme.durationBase }
            }
        }

        MouseArea {
            id: copyArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.copyToClipboard()
                root.copied()
            }
        }
    }

    TextEdit {
        id: clipboard

        visible: false
    }
}
