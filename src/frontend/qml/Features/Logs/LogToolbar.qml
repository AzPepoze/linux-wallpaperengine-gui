import QtQuick
import QtQuick.Templates as T
import LwpeGui.Controls
import LwpeGui.Theme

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
    readonly property int selectRadius: 6
    readonly property int selectPaddingLeft: 10
    readonly property int selectPaddingRight: 8
    readonly property int selectChevronSize: 12
    readonly property int selectChevronMargin: 6
    readonly property int popupGap: 4
    readonly property int popupRadius: 6
    readonly property int popupPadding: 4
    readonly property int popupMaxHeight: 300
    readonly property int optionPaddingX: 8
    readonly property int optionPaddingY: 6
    readonly property int optionRadius: 4
    readonly property int optionCheckSize: 14
    readonly property color selectIdleFill: Qt.rgba(1, 1, 1, 0.03)
    readonly property color selectHoverFill: Qt.rgba(1, 1, 1, 0.05)
    readonly property color selectIdleBorder: Qt.rgba(1, 1, 1, 0.06)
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

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        border.width: root.fieldBorderWidth
        border.color: input.activeFocus ? Theme.btnPrimaryBg : root.fieldIdleBorder

        Behavior on border.color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -root.focusRingWidth
            radius: root.fieldRadius + root.focusRingWidth
            color: "transparent"
            border.width: root.focusRingWidth
            border.color: root.focusRing
            opacity: input.activeFocus ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationBase }
            }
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

        Item {
            width: root.clearIconSize + 4
            height: root.clearIconSize + 4
            visible: input.text !== ""
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: clearHover.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent"

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }
            }

            Icon {
                anchors.centerIn: parent
                name: "close"
                size: root.clearIconSize
                color: clearHover.hovered ? Theme.textColor : Theme.textMuted

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }
            }

            HoverHandler {
                id: clearHover

                cursorShape: Qt.PointingHandCursor
            }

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

        background: Rectangle {
            radius: root.selectRadius
            color: select.open ? root.selectHoverFill : (select.hovered ? root.selectHoverFill : root.selectIdleFill)

            Behavior on color {
                EasedColorAnimation { duration: Theme.durationBase }
            }

            border.width: 1
            border.color: select.open ? Theme.btnPrimaryBg : root.selectIdleBorder

            Behavior on border.color {
                EasedColorAnimation { duration: Theme.durationBase }
            }
        }

        contentItem: Text {
            leftPadding: root.selectPaddingLeft
            rightPadding: root.selectPaddingRight + root.selectChevronSize + root.selectChevronMargin
            text: select.currentText
            font.family: Theme.fontFamily
            font.pixelSize: root.selectLabelSize
            color: Theme.textColor
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        indicator: Icon {
            x: select.width - width - root.selectPaddingRight
            y: (select.height - height) / 2
            name: "expand_more"
            size: root.selectChevronSize
            color: select.open ? Theme.btnPrimaryBg : Theme.textMuted

            Behavior on color {
                EasedColorAnimation { duration: Theme.durationBase }
            }
            rotation: select.open ? 180 : 0
            visible: select.count > 0

            Behavior on rotation {
                NumberAnimation {
                    duration: Theme.durationSlow
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }
        }

        delegate: T.ItemDelegate {
            id: compactOption

            required property var modelData
            required property int index

            width: select.popup.width
            padding: 0
            highlighted: compactOption.index === select.currentIndex

            contentItem: Text {
                leftPadding: root.optionPaddingX
                rightPadding: root.optionPaddingX + root.optionCheckSize + 12
                text: compactOption.modelData.label
                font.family: Theme.fontFamily
                font.pixelSize: root.selectLabelSize
                font.weight: compactOption.highlighted ? Font.Bold : Font.Medium
                color: compactOption.highlighted ? Theme.btnPrimaryBg : Theme.textColor

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }

                opacity: compactOption.highlighted ? 1 : 0.85

                Behavior on opacity {
                    EasedAnimation { duration: Theme.durationBase }
                }
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }

            background: Rectangle {
                radius: root.optionRadius
                color: compactOption.highlighted ? Theme.bgSurfaceActive : (compactOption.hovered ? Theme.bgSurfaceHover : "transparent")

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }
                border.width: compactOption.highlighted ? 1 : 0
                border.color: Theme.bgPrimaryTranslucent
            }

            Icon {
                opacity: compactOption.highlighted ? 1 : 0
                visible: opacity > 0
                name: "check"
                size: root.optionCheckSize
                color: Theme.btnPrimaryBg
                x: compactOption.width - width - root.optionPaddingX
                y: (compactOption.height - height) / 2

                Behavior on opacity {
                    EasedAnimation { duration: Theme.durationBase }
                }
            }

            implicitHeight: root.selectLabelSize * 1.5 + root.optionPaddingY * 2
        }

        popup: T.Popup {
            y: select.height + root.popupGap
            width: select.width
            height: Math.min(compactList.contentHeight + root.popupPadding * 2, root.popupMaxHeight)
            padding: root.popupPadding
            closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

            enter: Transition {
                ParallelAnimation {
                    EasedAnimation {
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: Theme.duration(200)
                    }

                    NumberAnimation {
                        property: "y"
                        from: select.height + root.popupGap - 10
                        to: select.height + root.popupGap
                        duration: Theme.duration(200)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.bezierCurve
                    }
                }
            }

            exit: Transition {
                EasedAnimation {
                    property: "opacity"
                    from: 1
                    to: 0
                    duration: Theme.duration(150)
                }
            }

            background: Rectangle {
                radius: root.popupRadius
                color: Theme.bgOverlay
                border.width: 1
                border.color: Theme.borderColorHover
            }

            contentItem: ListView {
                id: compactList

                clip: true
                implicitHeight: contentHeight
                model: select.delegateModel
                currentIndex: select.highlightedIndex
                boundsBehavior: Flickable.StopAtBounds
            }
        }
    }
}
