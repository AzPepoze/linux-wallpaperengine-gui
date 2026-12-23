pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme
import "ListSync.js" as ListSync

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property real widthShare: 0.32
    readonly property int minWidth: 180
    readonly property int maxWidth: 260
    readonly property int slideMs: 400
    readonly property int fadeMs: 200
    readonly property int padding: 16
    readonly property int gap: 6
    readonly property int rowHeight: 64
    readonly property int rowPadding: 8
    readonly property int rowGap: 12
    readonly property int rowColorMs: 200
    readonly property int rowMoveMs: 250
    readonly property real rowEnterScale: 0.8
    readonly property int coverSize: 48
    readonly property int iconSize: 22
    readonly property int buttonIconSize: 18
    readonly property int titleSize: 15
    readonly property int nameSize: 14
    readonly property int countSize: 13
    readonly property int borderWidth: 1
    readonly property int coverFadeMs: 200
    readonly property int newFormGap: 8
    readonly property int iconButtonGap: 8

    // ============================
    // Inputs
    // ============================
    required property var controller
    property bool shown: false

    // ============================
    // State
    // ============================
    property string draft: ""
    property bool drafting: false
    property bool animateItems: true
    readonly property real fullWidth: root.parent ? Math.min(root.maxWidth, Math.max(root.minWidth, root.parent.width * root.widthShare)) : root.minWidth

    // ============================
    // Helpers
    // ============================
    function enableItemAnimations() {
        root.animateItems = true;
    }

    function rowNames() {
        const names = [root.controller.randomAllName];
        for (let i = 0; i < root.controller.summaries.length; i++)
            names.push(root.controller.summaries[i].name);
        return names;
    }

    function syncRows() {
        ListSync.sync(rows, root.rowNames(), "name");
    }

    function startNew() {
        root.draft = "";
        root.drafting = true;
        nameInput.forceActiveFocus();
    }

    function cancelNew() {
        root.draft = "";
        root.drafting = false;
    }

    function submitNew() {
        const name = root.draft.trim();
        if (!name)
            return;
        root.controller.create(name);
        root.cancelNew();
    }

    // ============================
    // Main logic
    // ============================
    width: root.shown ? root.fullWidth : 0
    clip: true

    Behavior on width {
        EasedAnimation {
            duration: Theme.duration(root.slideMs)
        }
    }

    Component.onCompleted: root.syncRows()

    Connections {
        target: root.controller

        function onPlaylistRevisionChanged() {
            root.syncRows();
        }

        function onOpenNameChanged() {
            root.animateItems = false;
            Qt.callLater(root.enableItemAnimations);
        }
    }

    ListModel {
        id: rows
    }

    Rectangle {
        anchors.right: parent.right
        width: root.borderWidth
        height: parent.height
        color: Theme.borderColor
    }

    Item {
        id: body

        width: root.fullWidth
        height: root.height
        x: root.width - root.fullWidth
        opacity: root.shown ? 1 : 0

        Behavior on opacity {
            EasedAnimation {
                duration: Theme.duration(root.fadeMs)
            }
        }

        Text {
            id: title

            x: root.padding
            y: root.padding
            width: body.width - 2 * root.padding
            text: root.controller.label("playlist.view.title")
            color: Theme.textColor
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Flickable {
            id: flick

            x: root.padding
            y: title.y + title.height + root.gap
            width: body.width - 2 * root.padding
            height: body.height - y - root.padding
            contentWidth: width
            contentHeight: list.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: list

                width: flick.width
                spacing: root.gap

                ListView {
                    id: rowView

                    width: list.width
                    height: contentHeight
                    spacing: root.gap
                    interactive: false
                    model: rows

                    add: Transition {
                        enabled: root.animateItems

                        EasedAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.duration(root.rowMoveMs) }
                        EasedAnimation { property: "scale"; from: root.rowEnterScale; to: 1; duration: Theme.duration(root.rowMoveMs) }
                    }
                    remove: Transition {
                        enabled: root.animateItems

                        EasedAnimation { property: "opacity"; to: 0; duration: Theme.duration(root.rowMoveMs) }
                        EasedAnimation { property: "scale"; to: root.rowEnterScale; duration: Theme.duration(root.rowMoveMs) }
                    }
                    displaced: Transition {
                        enabled: root.animateItems

                        EasedAnimation { property: "y"; duration: Theme.duration(root.rowMoveMs) }
                        EasedAnimation { properties: "opacity,scale"; to: 1; duration: Theme.duration(root.rowMoveMs) }
                    }
                    move: Transition {
                        enabled: root.animateItems

                        EasedAnimation { property: "y"; duration: Theme.duration(root.rowMoveMs) }
                        EasedAnimation { properties: "opacity,scale"; to: 1; duration: Theme.duration(root.rowMoveMs) }
                    }

                    delegate: Rectangle {
                        id: row

                        required property string name
                        required property int index

                        readonly property bool opened: row.name === root.controller.openName
                        readonly property bool isRandom: row.name === root.controller.randomAllName
                        readonly property string cover: root.controller.coverOf(row.name)

                        width: list.width
                        height: root.rowHeight
                        radius: Theme.radiusLg
                        color: row.opened ? Theme.tintStrong : (hover.hovered ? Theme.tintSoft : "transparent")

                        Behavior on color {
                            EasedColorAnimation {
                                duration: Theme.duration(root.rowColorMs)
                            }
                        }

                        HoverHandler {
                            id: hover

                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            onTapped: root.controller.open(row.name)
                        }

                        PlaylistCover {
                            id: coverBox

                            x: root.rowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.coverSize
                            height: root.coverSize
                            source: row.cover
                            fallbackIcon: row.isRandom ? "shuffle" : "queue_music"
                            fallbackIconSize: root.iconSize
                            radius: Theme.radiusMd
                        }

                        Column {
                            x: coverBox.x + root.coverSize + root.rowGap
                            anchors.verticalCenter: parent.verticalCenter
                            width: row.width - x - root.rowPadding

                            Text {
                                width: parent.width
                                text: root.controller.nameText(row.name)
                                color: Theme.textColor
                                font.family: Theme.fontFamily
                                font.pixelSize: root.nameSize
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: root.controller.statusText(row.name)
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: root.countSize
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                Item {
                    width: list.width
                    height: root.drafting ? newForm.implicitHeight : newButton.implicitHeight

                    Button {
                        id: newButton

                        width: parent.width
                        variant: "secondary"
                        opacity: root.drafting ? 0 : 1
                        visible: opacity > 0
                        onClicked: root.startNew()

                        Behavior on opacity {
                            EasedAnimation {
                                duration: Theme.duration(root.coverFadeMs)
                            }
                        }

                        Icon {
                            name: "add"
                            size: root.buttonIconSize
                            color: Theme.btnPrimaryText
                        }
                        Text {
                            text: root.controller.label("playlist.view.newPlaylist")
                            color: Theme.btnPrimaryText
                            font.family: Theme.fontFamily
                            font.pixelSize: root.nameSize
                            font.weight: Font.DemiBold
                        }
                    }

                    Column {
                        id: newForm

                        width: parent.width
                        spacing: root.newFormGap
                        opacity: root.drafting ? 1 : 0
                        visible: opacity > 0

                        Behavior on opacity {
                            EasedAnimation {
                                duration: Theme.duration(root.coverFadeMs)
                            }
                        }

                        Input {
                            id: nameInput

                            width: parent.width
                            placeholderText: root.controller.label("playlist.settings.namePlaceholder")
                            text: root.draft
                            onTextEdited: root.draft = text
                            Keys.onReturnPressed: root.submitNew()
                            Keys.onEnterPressed: root.submitNew()
                            Keys.onEscapePressed: root.cancelNew()
                        }

                        Row {
                            spacing: root.iconButtonGap

                            IconButton {
                                icon: "save"
                                tone: "success"
                                onClicked: root.submitNew()
                            }

                            IconButton {
                                icon: "close"
                                onClicked: root.cancelNew()
                            }
                        }
                    }
                }
            }

            SmoothWheelScroll {
                flickable: flick
            }

            AppScrollBar {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                flickable: flick
            }
        }
    }
}
