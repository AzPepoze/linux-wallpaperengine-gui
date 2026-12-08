import QtQuick
import QtQuick.Templates as T
import Wpe.Controls
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string searchText: ""
    property string levelFilter: "all"
    property var levelOptions: []
    property string placeholder: ""
    readonly property int controlHeight: 28
    readonly property int selectWidth: 110
    readonly property int selectLabelSize: 12
    readonly property int rowGap: 6
    readonly property int fieldRadius: 10
    readonly property int fieldBorderWidth: 1
    readonly property int focusRingWidth: 1
    readonly property int searchIconLeft: 10
    readonly property int searchIconSize: 14
    readonly property int clearIconSize: 12
    readonly property int paddingLeft: 30
    readonly property int paddingRight: 24
    readonly property real fieldFontSize: 12
    readonly property color fieldIdleFill: Qt.rgba(1, 1, 1, 0.03)
    readonly property color fieldFocusFill: Qt.rgba(1, 1, 1, 0.05)
    readonly property color fieldIdleBorder: Qt.rgba(1, 1, 1, 0.06)
    readonly property color focusRing: Qt.alpha(Theme.primaryRawRgb, 0.2)

    // ============================
    // Main logic
    // ============================
    implicitHeight: root.controlHeight

    Rectangle {
        id: field

        anchors.left: parent.left
        anchors.right: select.left
        anchors.rightMargin: root.rowGap
        anchors.verticalCenter: parent.verticalCenter
        height: root.controlHeight
        radius: root.fieldRadius
        color: input.activeFocus ? root.fieldFocusFill : root.fieldIdleFill
        border.width: root.fieldBorderWidth
        border.color: input.activeFocus ? Theme.btnPrimaryBg : root.fieldIdleBorder

        Rectangle {
            anchors.fill: parent
            anchors.margins: -root.focusRingWidth
            radius: root.fieldRadius + root.focusRingWidth
            color: "transparent"
            border.width: root.focusRingWidth
            border.color: root.focusRing
            visible: input.activeFocus
        }

        Icon {
            x: root.searchIconLeft
            anchors.verticalCenter: parent.verticalCenter
            name: "search"
            size: root.searchIconSize
            color: Theme.textMuted
        }

        T.TextField {
            id: input

            anchors.fill: parent
            leftPadding: root.paddingLeft
            rightPadding: root.paddingRight
            topPadding: 0
            bottomPadding: 0
            text: root.searchText
            color: Theme.textColor
            selectionColor: Theme.btnPrimaryBg
            selectedTextColor: Theme.btnPrimaryText
            font.family: Theme.fontFamily
            font.pixelSize: root.fieldFontSize
            verticalAlignment: TextInput.AlignVCenter
            selectByMouse: true
            clip: true
            background: Item {}
            onTextEdited: root.searchText = text
        }

        Text {
            x: root.paddingLeft
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: root.placeholder
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.fieldFontSize
        }

        Icon {
            visible: input.text !== ""
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            name: "close"
            size: root.clearIconSize
            color: Theme.textMuted

            TapHandler {
                onTapped: {
                    input.clear()
                    root.searchText = ""
                }
            }
        }
    }

    Select {
        id: select

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: root.selectWidth
        labelSize: root.selectLabelSize
        height: root.controlHeight
        value: root.levelFilter
        options: root.levelOptions
        onChanged: root.levelFilter = value
    }
}
