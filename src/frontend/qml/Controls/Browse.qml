import QtQuick
import QtQuick.Dialogs
import QtQuick.Templates as T
import LwpeGui.Theme
import "PathUtils.js" as PathUtils

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property bool dir: false
    property string placeholder: ""
    readonly property int buttonPaddingX: 20
    readonly property int buttonIconSize: 16
    readonly property int buttonGap: 8
    readonly property int buttonBorderWidth: 1
    readonly property int inputPaddingX: 16
    readonly property int inputPaddingY: 12
    readonly property real textSize: 14
    readonly property int borderWidth: 1
    readonly property int focusRingWidth: 3
    readonly property int minHeight: 44

    // ============================
    // State
    // ============================
    property string location: ""
    property string lastSelected: ""

    signal selected(string path)
    signal edited(string path)

    // ============================
    // Helpers
    // ============================
    function acceptPath(path) {
        root.location = path
        root.lastSelected = path
        root.selected(path)
    }

    // ============================
    // Main logic
    // ============================
    onLocationChanged: {
        if (!input.activeFocus)
            root.lastSelected = root.location
    }
    implicitWidth: 360
    implicitHeight: Math.max(root.minHeight, input.implicitHeight)
    radius: Theme.radiusLg
    color: root.activeFocus || input.activeFocus ? Theme.bgSurfaceActive : (hoverArea.containsMouse ? Theme.bgSurfaceHover : Theme.bgSurface)
    Behavior on color {
        EasedColorAnimation { duration: Theme.duration(Theme.durationBase) }
    }
    border.width: root.borderWidth
    border.color: input.activeFocus ? Theme.btnPrimaryBg : (hoverArea.containsMouse ? Theme.borderColorHover : Theme.borderColor)
    Behavior on border.color {
        EasedColorAnimation { duration: Theme.duration(Theme.durationBase) }
    }

    MouseArea {
        id: hoverArea

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    FolderDialog {
        id: folderDialog

        onAccepted: root.acceptPath(PathUtils.toLocalPath(selectedFolder))
    }

    FileDialog {
        id: fileDialog

        onAccepted: root.acceptPath(PathUtils.toLocalPath(selectedFile))
    }

    Row {
        anchors.fill: parent

        T.TextField {
            id: input

            width: root.width - browseButton.width
            height: root.height
            clip: true
            text: root.location
            placeholderText: root.placeholder
            placeholderTextColor: Theme.textMuted
            color: Theme.textColor
            selectionColor: Theme.btnPrimaryBg
            selectedTextColor: Theme.btnPrimaryText
            font.family: Theme.fontFamily
            font.pixelSize: root.textSize
            leftPadding: root.inputPaddingX
            rightPadding: root.inputPaddingX
            verticalAlignment: TextInput.AlignVCenter
            background: null
            selectByMouse: true
            onTextEdited: {
                root.location = text
                root.edited(text)
            }
            onEditingFinished: {
                if (input.text !== root.lastSelected)
                    root.acceptPath(input.text)
            }
        }

        Item {
            id: browseButton

            width: browseRow.implicitWidth + root.buttonPaddingX * 2
            height: root.height

            Item {
                anchors.fill: parent
                anchors.topMargin: root.borderWidth
                anchors.rightMargin: root.borderWidth
                anchors.bottomMargin: root.borderWidth
                clip: true

                Rectangle {
                    x: -radius
                    width: parent.width + radius
                    height: parent.height
                    radius: Theme.radiusLg - root.borderWidth
                    color: browseArea.containsMouse ? Theme.btnPrimaryBg : Theme.bgSurfaceHover
                    Behavior on color {
                        EasedColorAnimation { duration: Theme.duration(Theme.durationBase) }
                    }
                }
            }

            Rectangle {
                width: root.buttonBorderWidth
                height: parent.height
                color: Theme.borderColor
            }

            Row {
                id: browseRow

                anchors.centerIn: parent
                spacing: root.buttonGap

                Icon {
                    name: "folder_open"
                    size: root.buttonIconSize
                    color: browseArea.containsMouse ? Theme.btnPrimaryText : Theme.textColor
                    Behavior on color {
                        EasedColorAnimation { duration: Theme.duration(Theme.durationBase) }
                    }
                    opacity: 0.7
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: Strings.t("ui.browse")
                    color: browseArea.containsMouse ? Theme.btnPrimaryText : Theme.textColor
                    Behavior on color {
                        EasedColorAnimation { duration: Theme.duration(Theme.durationBase) }
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: root.textSize
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: browseArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dir ? folderDialog.open() : fileDialog.open()
            }
        }
    }
}
