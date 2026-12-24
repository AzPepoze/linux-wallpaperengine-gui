pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Layout
import LwpeGui.Theme
import "ListSync.js" as ListSync

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int sidePadding: 20
    readonly property int barPaddingTop: 12
    readonly property int barPaddingBottom: 8
    readonly property int barSpacing: 8
    readonly property int nameSize: 20
    readonly property int nameMinWidth: 120
    readonly property int nameCountGap: 2
    readonly property int countSize: 13
    readonly property int nameIconGap: 8
    readonly property int editIconSize: 16
    readonly property int nameIconSpace: root.nameIconGap + root.editIconSize
    readonly property int controlHeight: 38
    readonly property int labelSize: 14
    readonly property int gridGap: 12
    readonly property int cardsColumnWidth: 132
    readonly property int headingPaddingY: 10
    readonly property int headingSize: 15
    readonly property int enterOffset: -14
    readonly property int enterMs: 300
    readonly property int resizeMs: 250
    readonly property int stepIconSize: 16
    readonly property int stepSize: 32
    readonly property int fadeMs: 200
    readonly property int intervalBoxPadding: 10
    readonly property int intervalGap: 4
    readonly property int numberWidth: 56
    readonly property int renameWidth: 240
    readonly property int warningHeight: 220
    readonly property int dragThreshold: 6
    readonly property int narrowWidth: 560
    readonly property int labelHideWidth: 260
    readonly property int menuButtonSize: 38
    readonly property int menuIconSize: 20
    readonly property int menuGap: 4
    readonly property real draggedOpacity: 0.35
    readonly property int cardAddMs: 300
    readonly property int cardRemoveMs: 250
    readonly property int cardMoveMs: 250
    readonly property real cardHiddenOpacity: 0
    readonly property real cardHiddenScale: 0.6
    readonly property real cardRestOpacity: 1
    readonly property real cardRestScale: 1
    readonly property string stepDownIcon: "remove"
    readonly property string stepUpIcon: "add"
    readonly property string editIcon: "edit"
    readonly property string menuIcon: "more_vert"

    // ============================
    // Inputs
    // ============================
    required property var controller
    property bool shown: false
    property real scrolled: 0
    property string selectedFolder: ""

    // ============================
    // Signals
    // ============================
    signal wheeled(var event)

    // ============================
    // State
    // ============================
    readonly property bool configMissing: root.controller.playlists.configMissing
    readonly property bool cardsVisible: root.visible && root.y > -root.height
    readonly property bool narrow: root.width < root.narrowWidth
    readonly property bool editable: root.controller.hasActive
    readonly property bool menuOpen: Overlays.contextMenu !== null && Overlays.contextMenu.opened
    readonly property bool nameHovered: nameHover.hovered
    readonly property int columns: Math.max(1, Math.floor((cardsArea.gridWidth + root.gridGap) / root.cardsColumnWidth))
    readonly property int rowCount: Math.ceil(cards.count / root.columns)
    readonly property real cardSize: (cardsArea.gridWidth - root.gridGap * (root.columns - 1)) / root.columns
    readonly property real cardStep: root.cardSize + root.gridGap
    property bool animateItems: true
    property bool renaming: false
    property string renameDraft: ""
    property string dragPath: ""
    property string pressPath: ""
    property int pressIndex: -1
    property int dragIndex: -1
    property point pressPoint: Qt.point(0, 0)
    property bool dragging: false
    property bool justDragged: false

    // ============================
    // Helpers
    // ============================
    function label(key, params) {
        return root.controller.label(key, params);
    }

    function syncCards() {
        if (root.dragging)
            return;
        ListSync.sync(cards, root.controller.playlistItems, "path");
    }

    function enableItemAnimations() {
        root.animateItems = true;
    }

    function startRename() {
        root.renameDraft = root.controller.openName;
        root.renaming = true;
        renameInput.forceActiveFocus();
    }

    function cancelRename() {
        root.renameDraft = "";
        root.renaming = false;
    }

    function submitRename() {
        const name = root.renameDraft.trim();
        if (!name)
            return;
        root.controller.rename(name);
        root.cancelRename();
    }

    function menuItems() {
        return [
            { label: root.label("playlist.settings.rename"), icon: root.editIcon, action: () => root.startRename() },
            { divider: true },
            { label: root.label("playlist.settings.delete"), icon: "delete", danger: true, action: () => root.controller.deleteOpen() }
        ];
    }

    function openMenu() {
        const origin = moreButton.mapToItem(null, 0, 0);
        const menuWidth = Overlays.contextMenu ? Overlays.contextMenu.menuWidth : 0;
        const menuX = origin.x + moreButton.width - menuWidth;
        const menuY = origin.y + moreButton.height + root.menuGap;
        Overlays.showContextMenu(menuX, menuY, root.menuItems(), root.controller.nameText(root.controller.openName));
    }

    function pressCard(path, index, point) {
        root.pressPath = path;
        root.pressIndex = index;
        root.pressPoint = point;
        root.dragging = false;
        root.justDragged = false;
    }

    function moveCard(point) {
        if (!root.dragging) {
            const distance = Math.hypot(point.x - root.pressPoint.x, point.y - root.pressPoint.y);
            if (distance < root.dragThreshold)
                return;
            root.startDrag();
        }
        root.followPointer(point);
    }

    function startDrag() {
        root.dragging = true;
        root.dragPath = root.pressPath;
        root.dragIndex = root.pressIndex;
        floatingCard.title = root.controller.titleFor(root.pressPath);
        floatingCard.preview = root.controller.previewFor(root.pressPath);
    }

    function followPointer(point) {
        floatingCard.x = point.x - floatingCard.width / 2;
        floatingCard.y = point.y - floatingCard.height / 2;
        const local = root.mapToItem(cardsGrid, point.x, point.y);
        const target = root.slotAt(local);
        if (target !== root.dragIndex) {
            cards.move(root.dragIndex, target, 1);
            root.dragIndex = target;
        }
    }

    function slotAt(local) {
        const column = Math.min(root.columns - 1, Math.max(0, Math.floor(local.x / root.cardStep)));
        const row = Math.max(0, Math.floor(local.y / root.cardStep));
        return Math.min(cards.count - 1, row * root.columns + column);
    }

    function isSelected(path) {
        return root.selectedFolder !== "" && path.includes(root.selectedFolder);
    }

    function currentPaths() {
        const paths = [];
        for (let i = 0; i < cards.count; i++)
            paths.push(cards.get(i).path);
        return paths;
    }

    function releaseCard() {
        if (!root.dragging)
            return;
        const moved = root.dragIndex !== root.pressIndex;
        root.justDragged = true;
        root.dragging = false;
        root.dragPath = "";
        root.dragIndex = -1;
        if (moved)
            root.controller.reorder(root.currentPaths());
        root.syncCards();
    }

    function clickCard(path) {
        if (root.justDragged) {
            root.justDragged = false;
            return;
        }
        root.controller.activateItem(path);
    }

    function emptyTitle() {
        return root.controller.isRandom ? root.controller.nameText(root.controller.randomAllName) : root.label("playlist.view.emptyTitle");
    }

    function emptyText() {
        return root.controller.isRandom ? root.label("playlist.view.randomText") : root.label("playlist.view.emptyText");
    }

    function emptyIcon() {
        return root.controller.isRandom ? "shuffle" : "queue_music";
    }

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : implicitWidth
    height: inner.height
    visible: root.shown

    Connections {
        target: root.controller

        function onPlaylistRevisionChanged() {
            root.syncCards();
        }

        function onOpenNameChanged() {
            root.animateItems = false;
            root.cancelRename();
            root.syncCards();
            Qt.callLater(root.enableItemAnimations);
            enterAnimation.restart();
        }
    }

    Component.onCompleted: root.syncCards()

    ListModel {
        id: cards
    }

    ParallelAnimation {
        id: enterAnimation

        NumberAnimation {
            target: inner
            property: "opacity"
            from: 0
            to: 1
            duration: Theme.duration(root.enterMs)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: inner
            property: "y"
            from: root.enterOffset
            to: 0
            duration: Theme.duration(root.enterMs)
            easing.type: Easing.OutCubic
        }
    }

    Item {
        id: inner

        width: root.width
        height: column.implicitHeight

        Column {
            id: column

            width: parent.width

            Item {
                id: barArea

                width: column.width
                height: root.configMissing ? 0 : bar.height + root.barPaddingTop + root.barPaddingBottom
                visible: !root.configMissing

                Item {
                    id: bar

                    x: root.sidePadding
                    y: root.barPaddingTop
                    width: barArea.width - 2 * root.sidePadding
                    height: root.narrow ? nameBlock.height + root.barSpacing + rightGroup.height : Math.max(nameBlock.height, rightGroup.height)

                    Item {
                        id: nameBlock

                        x: 0
                        y: root.narrow ? 0 : (bar.height - nameBlock.height) / 2
                        width: root.narrow ? bar.width : Math.max(root.nameMinWidth, bar.width - rightGroup.width - root.barSpacing)
                        height: Math.max(nameColumn.height, renameRow.height)

                        Item {
                            id: nameColumn

                            width: nameBlock.width
                            height: nameText.height + root.nameCountGap + countText.height
                            opacity: root.renaming ? 0 : 1
                            enabled: !root.renaming

                            Behavior on opacity {
                                EasedAnimation {
                                    duration: Theme.duration(root.fadeMs)
                                }
                            }

                            Text {
                                id: nameText

                                width: nameBlock.width - (root.editable ? root.nameIconSpace : 0)
                                text: root.controller.nameText(root.controller.openName)
                                color: Theme.textColor
                                font.family: Theme.fontFamily
                                font.pixelSize: root.nameSize
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Item {
                                id: nameHotspot

                                x: 0
                                y: 0
                                width: Math.min(nameText.implicitWidth, nameText.width) + root.nameIconSpace
                                height: nameText.height
                                enabled: root.editable

                                HoverHandler {
                                    id: nameHover

                                    cursorShape: Qt.PointingHandCursor
                                }

                                TapHandler {
                                    onTapped: root.startRename()
                                }
                            }

                            Icon {
                                id: editIconItem

                                x: Math.min(nameText.implicitWidth, nameText.width) + root.nameIconGap
                                y: (nameText.height - height) / 2
                                visible: root.editable
                                name: root.editIcon
                                size: root.editIconSize
                                color: Theme.textMuted
                                opacity: root.nameHovered ? 1 : 0

                                Behavior on opacity {
                                    EasedAnimation {
                                        duration: Theme.duration(root.fadeMs)
                                    }
                                }
                            }

                            Text {
                                id: countText

                                y: nameText.height + root.nameCountGap
                                width: nameBlock.width
                                text: root.controller.statusText(root.controller.openName)
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: root.countSize
                                elide: Text.ElideRight
                            }
                        }

                        Item {
                            id: renameRow

                            height: renameInput.height
                            visible: root.renaming || opacity > 0
                            opacity: root.renaming ? 1 : 0
                            enabled: root.renaming

                            Behavior on opacity {
                                EasedAnimation {
                                    duration: Theme.duration(root.fadeMs)
                                }
                            }

                            Input {
                                id: renameInput

                                width: root.renameWidth
                                anchors.verticalCenter: parent.verticalCenter
                                placeholderText: root.label("playlist.settings.namePlaceholder")
                                text: root.renameDraft
                                onTextEdited: root.renameDraft = text
                                Keys.onReturnPressed: root.submitRename()
                                Keys.onEnterPressed: root.submitRename()
                                Keys.onEscapePressed: root.cancelRename()
                            }

                            IconButton {
                                id: saveButton

                                anchors.left: renameInput.right
                                anchors.leftMargin: root.barSpacing
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "save"
                                tone: "success"
                                onClicked: root.submitRename()
                            }

                            IconButton {
                                anchors.left: saveButton.right
                                anchors.leftMargin: root.barSpacing
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "close"
                                onClicked: root.cancelRename()
                            }
                        }
                    }

                    WrapRow {
                        id: rightGroup

                        x: root.narrow ? 0 : bar.width - rightGroup.width
                        y: root.narrow ? nameBlock.height + root.barSpacing : (bar.height - rightGroup.height) / 2
                        width: root.narrow ? bar.width : intervalBox.width + root.barSpacing + playButton.width + (moreButton.visible ? root.barSpacing + moreButton.width : 0)
                        height: rightGroup.contentHeight
                        spacing: root.barSpacing

                        Rectangle {
                            id: intervalBox

                            height: root.controlHeight
                            width: intervalRow.implicitWidth + 2 * root.intervalBoxPadding
                            radius: Theme.radiusMd
                            color: Theme.tintSoft

                            Row {
                                id: intervalRow

                                anchors.centerIn: parent
                                spacing: root.intervalGap

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: bar.width >= root.labelHideWidth
                                    text: root.label("playlist.view.every")
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: root.labelSize
                                }

                                Rectangle {
                                    width: root.stepSize
                                    height: root.stepSize
                                    anchors.verticalCenter: parent.verticalCenter
                                    radius: Theme.radiusMd
                                    color: stepDownArea.containsMouse ? Theme.tintMedium : "transparent"

                                    Behavior on color {
                                        EasedColorAnimation {
                                            duration: Theme.duration(root.fadeMs)
                                        }
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: root.stepDownIcon
                                        size: root.stepIconSize
                                        color: Theme.textColor
                                    }

                                    MouseArea {
                                        id: stepDownArea

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.controller.stepDown()
                                    }
                                }

                                TextInput {
                                    id: numberInput

                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.numberWidth
                                    horizontalAlignment: TextInput.AlignHCenter
                                    text: root.controller.intervalText
                                    color: Theme.textColor
                                    selectionColor: Theme.btnPrimaryBg
                                    selectedTextColor: Theme.btnPrimaryText
                                    font.family: Theme.fontFamilyMono
                                    font.pixelSize: root.labelSize
                                    font.weight: Font.Bold
                                    selectByMouse: true
                                    validator: DoubleValidator {
                                        bottom: 0
                                    }
                                    onTextEdited: root.controller.editInterval(text)
                                }

                                Rectangle {
                                    width: root.stepSize
                                    height: root.stepSize
                                    anchors.verticalCenter: parent.verticalCenter
                                    radius: Theme.radiusMd
                                    color: stepUpArea.containsMouse ? Theme.tintMedium : "transparent"

                                    Behavior on color {
                                        EasedColorAnimation {
                                            duration: Theme.duration(root.fadeMs)
                                        }
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: root.stepUpIcon
                                        size: root.stepIconSize
                                        color: Theme.textColor
                                    }

                                    MouseArea {
                                        id: stepUpArea

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.controller.stepUp()
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: bar.width >= root.labelHideWidth
                                    text: root.label("playlist.view.minutes")
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: root.labelSize
                                }
                            }
                        }

                        PlaylistPlayButton {
                            id: playButton

                            height: root.controlHeight
                            topPadding: (height - contentItem.implicitHeight) / 2
                            bottomPadding: topPadding
                            controller: root.controller
                        }

                        Rectangle {
                            id: moreButton

                            visible: root.editable
                            width: root.menuButtonSize
                            height: root.menuButtonSize
                            radius: height / 2
                            color: root.menuOpen ? Theme.tintStrong : (moreArea.containsMouse ? Theme.tintSoft : "transparent")

                            Behavior on color {
                                EasedColorAnimation {
                                    duration: Theme.duration(root.fadeMs)
                                }
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: root.menuIcon
                                size: root.menuIconSize
                                color: Theme.textColor
                            }

                            MouseArea {
                                id: moreArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openMenu()
                            }
                        }
                    }
                }
            }

            Item {
                id: warningArea

                width: column.width
                height: root.configMissing ? root.warningHeight : 0
                visible: root.configMissing

                StatusState {
                    objectName: "playlistConfigWarning"

                    anchors.centerIn: parent
                    severity: "error"
                    icon: "warning"
                    title: root.label("warnings.path.weConfigTitle")
                    message: root.label("warnings.path.weConfigDesc")
                    actionText: root.label("warnings.path.weConfigAction")
                    onActionTriggered: Navigation.setView("settings")
                }
            }

            Item {
                id: cardsArea

                readonly property real gridWidth: cardsArea.width - 2 * root.sidePadding
                readonly property real contentHeight: cards.count > 0 ? cardsGrid.height : emptyArea.height

                width: column.width
                height: root.configMissing ? 0 : cardsArea.contentHeight + 2 * root.gridGap
                visible: !root.configMissing

                Behavior on height {
                    EasedAnimation {
                        duration: Theme.duration(root.resizeMs)
                    }
                }

                GridView {
                    id: cardsGrid

                    x: root.sidePadding
                    y: root.gridGap
                    width: root.columns * root.cardStep + 1
                    height: Math.max(0, root.rowCount * root.cardStep - root.gridGap)
                    cellWidth: root.cardStep
                    cellHeight: root.cardStep
                    interactive: false
                    clip: false
                    model: cards

                    add: Transition {
                        enabled: root.animateItems

                        EasedAnimation { property: "opacity"; from: root.cardHiddenOpacity; to: root.cardRestOpacity; duration: Theme.duration(root.cardAddMs) }
                        EasedAnimation { property: "scale"; from: root.cardHiddenScale; to: root.cardRestScale; duration: Theme.duration(root.cardAddMs) }
                    }
                    remove: Transition {
                        enabled: root.animateItems

                        EasedAnimation { property: "opacity"; to: root.cardHiddenOpacity; duration: Theme.duration(root.cardRemoveMs) }
                        EasedAnimation { property: "scale"; to: root.cardHiddenScale; duration: Theme.duration(root.cardRemoveMs) }
                    }
                    displaced: Transition {
                        enabled: root.animateItems

                        EasedAnimation { properties: "x,y"; duration: Theme.duration(root.cardMoveMs) }
                        EasedAnimation { property: "opacity"; to: root.cardRestOpacity; duration: Theme.duration(root.cardMoveMs) }
                        EasedAnimation { property: "scale"; to: root.cardRestScale; duration: Theme.duration(root.cardMoveMs) }
                    }
                    move: Transition {
                        enabled: root.animateItems

                        EasedAnimation { properties: "x,y"; duration: Theme.duration(root.cardMoveMs) }
                        EasedAnimation { property: "opacity"; to: root.cardRestOpacity; duration: Theme.duration(root.cardMoveMs) }
                        EasedAnimation { property: "scale"; to: root.cardRestScale; duration: Theme.duration(root.cardMoveMs) }
                    }

                    delegate: Item {
                        id: slot

                        required property string path
                        required property int index

                        width: root.cardSize
                        height: root.cardSize

                        Item {
                            id: body

                            anchors.fill: parent
                            opacity: root.dragging && root.dragPath === slot.path ? root.draggedOpacity : 1

                            MouseArea {
                                id: slotArea

                                anchors.fill: parent
                                onPressed: (mouse) => root.pressCard(slot.path, slot.index, slotArea.mapToItem(root, mouse.x, mouse.y))
                                onPositionChanged: (mouse) => {
                                    if (slotArea.pressed)
                                        root.moveCard(slotArea.mapToItem(root, mouse.x, mouse.y));
                                }
                                onReleased: root.releaseCard()
                                onClicked: root.clickCard(slot.path)
                            }

                            PlaylistWallpaperCard {
                                size: root.cardSize
                                title: root.controller.titleFor(slot.path)
                                preview: root.controller.previewFor(slot.path)
                                selected: root.isSelected(slot.path)
                                onScreen: root.cardsVisible
                                onRemoveRequested: root.controller.removeItem(slot.index)
                            }
                        }
                    }
                }

                Item {
                    id: emptyArea

                    width: cardsArea.width
                    height: emptyStatus.implicitHeight
                    opacity: cards.count === 0 ? 1 : 0
                    visible: !root.configMissing && opacity > 0

                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation {
                                duration: cards.count === 0 ? Theme.duration(root.cardRemoveMs) : 0
                            }
                            EasedAnimation {
                                duration: Theme.duration(root.fadeMs)
                            }
                        }
                    }

                    StatusState {
                        id: emptyStatus

                        anchors.centerIn: parent
                        severity: "info"
                        icon: root.emptyIcon()
                        title: root.emptyTitle()
                        message: root.emptyText()
                    }
                }
            }

            Item {
                id: headingArea

                width: column.width
                height: heading.implicitHeight + 2 * root.headingPaddingY

                Text {
                    id: heading

                    x: root.sidePadding
                    y: root.headingPaddingY
                    text: root.label("playlist.view.library")
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.headingSize
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    WheelHandler {
        onWheel: (event) => root.wheeled(event)
    }

    PlaylistWallpaperCard {
        id: floatingCard

        visible: root.dragging
        z: 1
        size: root.cardSize
        opacity: 0.9
        enabled: false
    }
}
