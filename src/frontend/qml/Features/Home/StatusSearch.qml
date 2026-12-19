pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int barHeight: Theme.toolbarControlHeight
    readonly property int paddingX: 12
    readonly property int radius: 10
    readonly property int debounceMs: 200
    readonly property int fadeDuration: 150
    readonly property int slideOffset: 4
    readonly property int layerSpacing: 8
    readonly property int labelSize: 14
    readonly property int valueSize: 14
    readonly property int inputSize: 14
    readonly property int iconSizeSearch: 15
    readonly property int iconSizeInput: 17
    readonly property int clearSize: 15
    readonly property int focusRingWidth: 3
    readonly property int titleSlideOffset: 10
    readonly property int titleFlyDuration: 300
    readonly property int titleEnterDelay: 100

    // ============================
    // Inputs
    // ============================
    required property var i18n
    property string activeTitle: ""
    property string searchText: ""

    signal searchSubmitted(string text)

    // ============================
    // State
    // ============================
    property bool hovered: false
    readonly property bool pinned: input.activeFocus || root.searchText.trim().length > 0
    readonly property bool showSearch: root.hovered || root.pinned
    property var slotTitles: ["", ""]
    property int frontSlot: 0

    // ============================
    // Helpers
    // ============================
    function setSlotTitle(slot, title) {
        const titles = root.slotTitles.slice()
        titles[slot] = title
        root.slotTitles = titles
    }

    function showTitle(title) {
        const outgoing = root.frontSlot
        const incoming = 1 - outgoing
        const hadTitle = root.slotTitles[outgoing] !== ""
        root.setSlotTitle(incoming, title)
        root.frontSlot = incoming
        const incomingText = titleRepeater.itemAt(incoming)
        if (!hadTitle) {
            incomingText.showNow()
            return
        }
        titleRepeater.itemAt(outgoing).leave()
        incomingText.enter()
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: 240
    implicitHeight: root.barHeight

    Component.onCompleted: root.showTitle(root.activeTitle)

    onActiveTitleChanged: root.showTitle(root.activeTitle)

    onSearchTextChanged: {
        if (root.searchText === "" && input.text !== "") {
            debounce.stop()
            input.text = ""
        }
    }

    function clearSearch() {
        debounce.stop()
        input.text = ""
        root.searchSubmitted("")
        input.forceActiveFocus()
    }

    function focusSearch() {
        input.forceActiveFocus()
        input.selectAll()
    }

    Timer {
        id: debounce

        interval: root.debounceMs
        onTriggered: root.searchSubmitted(input.text)
    }

    Rectangle {
        id: frame

        anchors.fill: parent
        radius: root.radius
        color: root.showSearch ? Theme.bgSurface : (frameArea.containsMouse ? Theme.bgSurfaceHover : "transparent")
        border.width: 1
        border.color: input.activeFocus ? Theme.btnPrimaryBg : (root.showSearch ? Theme.borderColor : "transparent")

        Behavior on color { EasedColorAnimation { duration: Theme.durationBase } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -root.focusRingWidth
            radius: root.radius + root.focusRingWidth
            color: "transparent"
            border.width: root.focusRingWidth
            border.color: Theme.focusRingLight
            visible: input.activeFocus
        }

        MouseArea {
            id: frameArea

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onContainsMouseChanged: root.hovered = containsMouse
        }

        Row {
            id: statusLayer

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: root.paddingX
            anchors.rightMargin: root.paddingX
            spacing: root.layerSpacing
            opacity: root.showSearch ? 0 : 1
            transform: Translate {
                y: root.showSearch ? -root.slideOffset : 0

                Behavior on y { EasedAnimation { duration: Theme.duration(root.fadeDuration) } }
            }
            visible: opacity > 0

            Behavior on opacity { EasedAnimation { duration: Theme.duration(root.fadeDuration) } }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(0, statusLayer.width - hintIcon.width - root.layerSpacing * 2))
                text: Strings.tr(root.i18n, "wallpaper.toolbar.currentlyUsing")
                elide: Text.ElideRight
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.labelSize
                font.weight: Font.DemiBold
            }

            Item {
                id: titleSlot

                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, statusLayer.width - x - hintIcon.width - root.layerSpacing * 2)

                Repeater {
                    id: titleRepeater

                    model: 2

                    delegate: Text {
                        id: titleText

                        required property int index

                        function showNow() {
                            enterAnimation.stop()
                            leaveAnimation.stop()
                            titleShift.y = 0
                            titleText.opacity = 1
                        }

                        function enter() {
                            leaveAnimation.stop()
                            titleShift.y = root.titleSlideOffset
                            titleText.opacity = 0
                            enterAnimation.restart()
                        }

                        function leave() {
                            enterAnimation.stop()
                            leaveAnimation.restart()
                        }

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.slotTitles[titleText.index]
                        elide: Text.ElideRight
                        color: Theme.btnPrimaryBg
                        font.family: Theme.fontFamily
                        font.pixelSize: root.valueSize
                        font.weight: Font.Bold
                        font.capitalization: Font.AllUppercase
                        opacity: 0

                        transform: Translate {
                            id: titleShift

                            y: 0
                        }

                        SequentialAnimation {
                            id: enterAnimation

                            PauseAnimation {
                                duration: Theme.duration(root.titleEnterDelay)
                            }
                            ParallelAnimation {
                                NumberAnimation {
                                    target: titleShift
                                    property: "y"
                                    to: 0
                                    duration: Theme.duration(root.titleFlyDuration)
                                    easing.type: Easing.OutCubic
                                }
                                NumberAnimation {
                                    target: titleText
                                    property: "opacity"
                                    to: 1
                                    duration: Theme.duration(root.titleFlyDuration)
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        ParallelAnimation {
                            id: leaveAnimation

                            NumberAnimation {
                                target: titleShift
                                property: "y"
                                to: -root.titleSlideOffset
                                duration: Theme.duration(root.titleFlyDuration)
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: titleText
                                property: "opacity"
                                to: 0
                                duration: Theme.duration(root.titleFlyDuration)
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }

            Icon {
                id: hintIcon

                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: root.iconSizeSearch
                color: Theme.textMuted
                opacity: 0.5
            }
        }

        Row {
            id: searchLayer

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: root.paddingX
            anchors.rightMargin: root.paddingX
            spacing: root.layerSpacing
            opacity: root.showSearch ? 1 : 0
            transform: Translate {
                y: root.showSearch ? 0 : root.slideOffset

                Behavior on y { EasedAnimation { duration: Theme.duration(root.fadeDuration) } }
            }
            enabled: root.showSearch

            Behavior on opacity { EasedAnimation { duration: Theme.duration(root.fadeDuration) } }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: root.iconSizeInput
                color: Theme.textMuted
            }

            Item {
                width: searchLayer.width - root.iconSizeInput - (clearButton.visible ? clearButton.width : 0) - root.layerSpacing * 2
                height: input.implicitHeight
                anchors.verticalCenter: parent.verticalCenter

                TextInput {
                    id: input

                    anchors.fill: parent
                    color: Theme.textColor
                    selectionColor: Theme.btnPrimaryBg
                    font.family: Theme.fontFamily
                    font.pixelSize: root.inputSize
                    font.weight: Font.Medium
                    clip: true
                    verticalAlignment: TextInput.AlignVCenter
                    onTextEdited: debounce.restart()
                    Keys.onEscapePressed: (event) => {
                        if (input.text.trim().length > 0) {
                            root.clearSearch()
                        } else {
                            input.focus = false
                            root.hovered = false
                        }
                        event.accepted = true
                    }

                    Text {
                        anchors.fill: parent
                        visible: input.text.length === 0
                        text: Strings.tr(root.i18n, "wallpaper.search.placeholder")
                        color: Theme.textMuted
                        opacity: 0.7
                        font: input.font
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            Rectangle {
                id: clearButton

                anchors.verticalCenter: parent.verticalCenter
                visible: input.text.length > 0
                width: root.clearSize + 4
                height: width
                radius: width / 2
                color: clearArea.containsMouse ? Theme.bgSurfaceActive : "transparent"

                Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: root.clearSize
                    color: clearArea.containsMouse ? Theme.textColor : Theme.textMuted
                }

                MouseArea {
                    id: clearArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.clearSearch()
                }
            }
        }
    }

    Shortcut {
        sequence: "Ctrl+F"
        onActivated: root.focusSearch()
    }

    Shortcut {
        sequence: "/"
        context: Qt.ApplicationShortcut
        enabled: !input.activeFocus
        onActivated: root.focusSearch()
    }
}
