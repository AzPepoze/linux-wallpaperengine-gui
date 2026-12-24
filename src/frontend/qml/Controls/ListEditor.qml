pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import LwpeGui.Theme
import "PathUtils.js" as PathUtils

Column {
    id: root

    // ============================
    // Config
    // ============================
    property string label: ""
    property string placeholder: Strings.t("ui.addItem")
    property bool pathMode: false
    readonly property int columnSpacing: 12
    readonly property int rowGap: 8
    readonly property int listRadius: 8
    readonly property int listPadding: 8
    readonly property int listMinHeight: 120
    readonly property int listMaxHeight: 350
    readonly property int pathListPadding: 12
    readonly property int pathListMinHeight: 100
    readonly property int pathListMaxHeight: 400
    readonly property int rowPaddingX: 14
    readonly property int rowPaddingY: 12
    readonly property int rowRadius: 8
    readonly property int actionGap: 4
    readonly property int addPaddingX: 24
    readonly property int labelSize: 14
    readonly property int textSize: 14
    readonly property int emptySize: 12
    readonly property int emptyPadding: 12
    readonly property color pathListFill: Qt.rgba(0, 0, 0, 0.2)
    readonly property string emptyText: root.pathMode ? Strings.t("ui.noFolders") : Strings.t("ui.noItems")

    // ============================
    // State
    // ============================
    property var items: []
    property string newItem: ""
    property int editingIndex: -1
    property string editingValue: ""
    property bool browseForEdit: false
    readonly property bool canAdd: root.newItem.trim() !== ""

    signal changed(var items)
    signal openRequested(string path)

    // ============================
    // Helpers
    // ============================
    function commitItems(next) {
        root.items = next
        root.changed(next)
    }

    function addItem(value) {
        const text = (value ?? root.newItem).trim()
        if (text === "")
            return
        root.commitItems(root.items.concat([text]))
        root.newItem = ""
    }

    function removeItem(index) {
        root.commitItems(root.items.filter((_, i) => i !== index))
        if (root.editingIndex === index)
            root.cancelEdit()
        else if (root.editingIndex > index)
            root.editingIndex -= 1
    }

    function startEdit(index) {
        root.editingIndex = index
        root.editingValue = root.items[index]
    }

    function saveEdit() {
        const text = root.editingValue.trim()
        if (text === "")
            return
        const next = root.items.slice()
        next[root.editingIndex] = text
        root.editingIndex = -1
        root.commitItems(next)
    }

    function cancelEdit() {
        root.editingIndex = -1
        root.editingValue = ""
    }

    function acceptBrowsed(url) {
        const path = PathUtils.toLocalPath(url)
        if (root.browseForEdit)
            root.editingValue = path
        else
            root.addItem(path)
    }

    // ============================
    // Main logic
    // ============================
    spacing: root.columnSpacing
    width: parent ? parent.width : implicitWidth

    FolderDialog {
        id: folderDialog

        onAccepted: root.acceptBrowsed(folderDialog.selectedFolder)
    }

    Text {
        visible: root.label !== ""
        text: root.label
        color: Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: root.labelSize
        font.weight: Font.DemiBold
    }

    Rectangle {
        id: frame

        readonly property int padding: root.pathMode ? root.pathListPadding : root.listPadding
        readonly property int contentHeight: list.contentHeight + padding * 2

        width: root.width
        height: Math.max(root.pathMode ? root.pathListMinHeight : root.listMinHeight,
                         Math.min(root.pathMode ? root.pathListMaxHeight : root.listMaxHeight, frame.contentHeight))
        radius: root.listRadius
        color: root.pathMode ? root.pathListFill : Theme.bgSurface
        border.width: 1
        border.color: Theme.borderColor

        ListView {
            id: list

            x: frame.padding
            y: frame.padding
            width: frame.width - frame.padding * 2
            height: frame.height - frame.padding * 2
            clip: true
            spacing: root.rowGap
            model: root.items
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                id: row

                required property string modelData
                required property int index

                readonly property bool editing: row.index === root.editingIndex

                width: list.width
                height: editing ? editRow.implicitHeight + root.rowPaddingY : viewRow.implicitHeight + root.rowPaddingY * 2
                radius: root.rowRadius
                color: row.editing ? Theme.bgSurfaceActive : (rowHover.hovered ? Theme.bgSurfaceHover : Theme.bgSurface)
                border.width: 1
                border.color: row.editing ? Theme.btnPrimaryBg : (rowHover.hovered ? Theme.borderColorHover : Theme.borderColor)

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }

                Behavior on border.color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }

                HoverHandler {
                    id: rowHover
                }

                Row {
                    id: viewRow

                    visible: !row.editing
                    x: root.rowPaddingX
                    y: root.rowPaddingY
                    width: row.width - root.rowPaddingX * 2
                    spacing: root.actionGap

                    Text {
                        width: viewRow.width - actions.width - viewRow.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData
                        elide: Text.ElideRight
                        color: Theme.textColor
                        font.family: root.pathMode ? Theme.fontFamilyMono : Theme.fontFamily
                        font.pixelSize: root.textSize
                        opacity: root.pathMode ? 0.9 : 1
                    }

                    Row {
                        id: actions

                        spacing: root.actionGap
                        anchors.verticalCenter: parent.verticalCenter

                        IconButton {
                            icon: "folder_open"
                            visible: root.pathMode
                            onClicked: root.openRequested(row.modelData)
                        }

                        IconButton {
                            icon: "edit"
                            onClicked: root.startEdit(row.index)
                        }

                        IconButton {
                            icon: "delete"
                            tone: "danger"
                            onClicked: root.removeItem(row.index)
                        }
                    }
                }

                Row {
                    id: editRow

                    visible: row.editing
                    x: root.pathMode ? root.rowPaddingX : 8
                    y: root.rowPaddingY / 2
                    width: row.width - x * 2
                    spacing: root.actionGap

                    Input {
                        width: editRow.width - saveButton.width - cancelButton.width - (browseEdit.visible ? browseEdit.width : 0) - editRow.spacing * 3
                        text: root.editingValue
                        focus: row.editing
                        onTextEdited: root.editingValue = text
                        onAccepted: root.saveEdit()
                        Keys.onEscapePressed: root.cancelEdit()
                    }

                    IconButton {
                        id: browseEdit

                        visible: root.pathMode
                        icon: "folder_open"
                        onClicked: {
                            root.browseForEdit = true
                            folderDialog.open()
                        }
                    }

                    IconButton {
                        id: saveButton

                        icon: "check"
                        tone: "success"
                        onClicked: root.saveEdit()
                    }

                    IconButton {
                        id: cancelButton

                        icon: "close"
                        onClicked: root.cancelEdit()
                    }
                }
            }
        }

        SmoothWheelScroll {
            flickable: list
            passWhenStuck: true
        }

        Text {
            anchors.centerIn: parent
            visible: root.items.length === 0
            text: root.emptyText
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.emptySize
            font.italic: true
        }
    }

    Row {
        id: addRow

        width: root.width
        spacing: root.actionGap * 2

        Input {
            width: addRow.width - addButton.width - (browseAdd.visible ? browseAdd.width : 0) - addRow.spacing * 2
            text: root.newItem
            placeholderText: root.placeholder
            onTextEdited: root.newItem = text
            onAccepted: root.addItem()
        }

        Button {
            id: browseAdd

            visible: root.pathMode
            variant: "ghost"
            onClicked: {
                root.browseForEdit = false
                folderDialog.open()
            }

            Icon {
                name: "folder_open"
                size: 18
                color: Theme.textColor
            }

            Text {
                text: Strings.t("ui.browse")
                color: Theme.textColor
                font: browseAdd.font
            }
        }

        Button {
            id: addButton

            variant: "primary"
            enabled: root.canAdd
            leftPadding: root.addPaddingX
            rightPadding: root.addPaddingX
            text: Strings.t("ui.add")
            onClicked: root.addItem()
        }
    }
}
