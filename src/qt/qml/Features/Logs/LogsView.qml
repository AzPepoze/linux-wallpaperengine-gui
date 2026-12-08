import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import Wpe.Controls
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    required property var logs
    property var tr: function (key) { return key }

    readonly property int viewPadding: 20
    readonly property int headerRadius: 20
    readonly property int headerPaddingX: 15
    readonly property int headerPaddingY: 10
    readonly property int headerGap: 10
    readonly property int headerItemGap: 12
    readonly property int headerRowHeight: 38
    readonly property real headingSize: 20
    readonly property int clearButtonHeight: 36
    readonly property int clearButtonPaddingX: 14
    readonly property int clearButtonRadius: 10
    readonly property int clearIconSize: 18
    readonly property int clearButtonGap: 8
    readonly property real clearLabelSize: 13.6
    readonly property real toggleLabelSize: 13.6
    readonly property int toggleIconSize: 18
    readonly property int toggleGap: 8
    readonly property int togglePaddingX: 14
    readonly property color clearHoverBorder: Qt.alpha(Theme.errorBg, 0.4)
    readonly property color clearHoverFill: Qt.alpha(Theme.errorBg, 0.2)
    readonly property color boxFill: Theme.mix(Theme.bgApp, Theme.colorBlack, 0.3)
    readonly property int toolbarHeight: 48
    readonly property int toolbarPaddingX: 10
    readonly property int actionGap: 4
    readonly property int toolbarGap: 8
    readonly property color toolbarFill: Qt.rgba(0, 0, 0, 0.12)
    readonly property color dividerFill: Qt.rgba(1, 1, 1, 0.06)
    readonly property color statusDividerFill: Qt.rgba(1, 1, 1, 0.04)
    readonly property int statusPaddingX: 14
    readonly property int statusPaddingY: 6
    readonly property int statusGap: 8
    readonly property real statusSize: 12.48
    readonly property real statusMutedOpacity: 0.8
    readonly property int listMarginX: 6
    readonly property int listMarginY: 12
    readonly property int autoScrollThreshold: 50
    readonly property int copyFeedbackMs: 2000
    readonly property int emptyWidth: 320
    readonly property int emptyIconSize: 48
    readonly property real emptyTitleSize: 17.6
    readonly property real emptyDescriptionSize: 13.6
    readonly property real emptyGap: 12
    readonly property real emptyOpacity: 0.5
    readonly property int scrollButtonSize: 32
    readonly property int scrollButtonRightInset: 6
    readonly property int scrollButtonBottomInset: 12
    readonly property int scrollButtonIconSize: 18
    readonly property int scrollButtonFlyDistance: 15
    readonly property int scrollButtonFadeMs: 250
    readonly property color scrollButtonBorder: Qt.rgba(1, 1, 1, 0.15)

    // ============================
    // State
    // ============================
    property bool autoScroll: true
    property bool copied: false
    property real longestRow: 0

    readonly property bool allSourcesHidden: !root.logs.showBackend && !root.logs.showFrontend && !root.logs.showWallpaper
    readonly property bool scrollButtonShown: !root.autoScroll && root.logs.count > 0

    // ============================
    // Helpers
    // ============================
    function forceScrollToBottom() {
        root.autoScroll = true
        list.positionViewAtEnd()
    }

    function measureLongestRow() {
        let longest = 0
        for (let i = 0; i < list.contentItem.children.length; ++i) {
            const item = list.contentItem.children[i]
            if (item.neededWidth !== undefined)
                longest = Math.max(longest, item.neededWidth)
        }
        root.longestRow = longest
    }

    function scheduleMeasure() {
        Qt.callLater(root.measureLongestRow)
    }

    function atBottom() {
        return list.contentHeight - list.contentY - list.height <= root.autoScrollThreshold
    }

    function levelOptions() {
        return [
            { label: root.tr("logs.toolbar.allLevels"), value: "all" },
            { label: root.tr("logs.toolbar.info"), value: "info" },
            { label: root.tr("logs.toolbar.success"), value: "success" },
            { label: root.tr("logs.toolbar.warning"), value: "warning" },
            { label: root.tr("logs.toolbar.error"), value: "error" }
        ]
    }

    // ============================
    // Main logic
    // ============================
    Component.onCompleted: Qt.callLater(root.forceScrollToBottom)

    Connections {
        target: root.logs

        function onFiltersChanged() { root.scheduleMeasure() }
        function onWrapTextChanged() { root.scheduleMeasure() }
    }

    Rectangle {
        id: header

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.viewPadding
        height: root.headerRowHeight + root.headerPaddingY * 2
        radius: root.headerRadius
        color: Theme.topBarBg

        Row {
            id: headerLeft

            anchors.left: parent.left
            anchors.leftMargin: root.headerPaddingX
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.headerItemGap

            Text {
                width: implicitWidth
                height: root.headerRowHeight
                verticalAlignment: Text.AlignVCenter
                text: root.tr("logs.viewer.systemLogs")
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.headingSize
                font.weight: Font.Bold
            }

            Rectangle {
                id: tabsSwitcher

                width: tabsRow.implicitWidth + 2 * tabsPadding + 2 * tabsBorder
                height: root.headerRowHeight
                radius: Theme.radiusFull
                color: Qt.rgba(1, 1, 1, 0.03)
                border.width: tabsBorder
                border.color: Qt.rgba(1, 1, 1, 0.06)

                readonly property int tabsPadding: 3
                readonly property int tabsBorder: 1

                Row {
                    id: tabsRow

                    x: tabsSwitcher.tabsPadding + tabsSwitcher.tabsBorder
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    LogSourceTab {
                        icon: "dns"
                        label: root.tr("logs.viewer.backgroundLogs")
                        tooltip: "Toggle Background logs"
                        count: root.logs.backendCount
                        shown: root.logs.showBackend
                        onToggled: root.logs.showBackend = !root.logs.showBackend
                    }

                    LogSourceTab {
                        icon: "terminal"
                        label: root.tr("logs.viewer.uiLogs")
                        tooltip: "Toggle UI logs"
                        count: root.logs.frontendCount
                        shown: root.logs.showFrontend
                        onToggled: root.logs.showFrontend = !root.logs.showFrontend
                    }

                    LogSourceTab {
                        icon: "wallpaper"
                        label: root.tr("logs.viewer.wallpaperLogs")
                        tooltip: "Toggle Wallpaper logs"
                        count: root.logs.wallpaperCount
                        shown: root.logs.showWallpaper
                        onToggled: root.logs.showWallpaper = !root.logs.showWallpaper
                    }
                }
            }

            Item {
                width: wrapToggle.width
                height: root.headerRowHeight

                Text {
                    id: wrapLabelMetrics

                    visible: false
                    text: "Wrap Text"
                    font.family: Theme.fontFamily
                    font.pixelSize: root.toggleLabelSize
                    font.weight: Font.DemiBold
                }

                ToggleButton {
                    id: wrapToggle

                    width: root.toggleIconSize + root.toggleGap + wrapLabelMetrics.implicitWidth + root.togglePaddingX * 2
                    height: root.headerRowHeight
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "wrap_text"
                    label: "Wrap Text"
                    checked: root.logs.wrapText
                    onToggled: root.logs.wrapText = checked
                }
            }
        }

        Rectangle {
            id: clearButton

            anchors.right: parent.right
            anchors.rightMargin: root.headerPaddingX
            anchors.verticalCenter: parent.verticalCenter
            width: clearRow.implicitWidth + root.clearButtonPaddingX * 2
            height: root.clearButtonHeight
            radius: root.clearButtonRadius
            color: clearHover.hovered ? root.clearHoverFill : Theme.errorBgTranslucent
            border.width: 1
            border.color: clearHover.hovered ? root.clearHoverBorder : Theme.errorBorder

            Row {
                id: clearRow

                anchors.centerIn: parent
                spacing: root.clearButtonGap

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "delete"
                    size: root.clearIconSize
                    color: clearHover.hovered ? Theme.textColor : Theme.errorColor
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.tr("logs.viewer.clearAll")
                    color: clearHover.hovered ? Theme.textColor : Theme.errorColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.clearLabelSize
                    font.weight: Font.DemiBold
                }
            }

            HoverHandler {
                id: clearHover

                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                onTapped: root.logs.clearAll()
            }
        }
    }

    Rectangle {
        id: box

        anchors.top: header.bottom
        anchors.topMargin: root.headerGap
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.viewPadding
        anchors.rightMargin: root.viewPadding
        anchors.bottomMargin: root.viewPadding
        radius: Theme.radiusLg
        color: root.boxFill
        border.width: 1
        border.color: Theme.borderColor
        clip: true

        Rectangle {
            id: toolbar

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.toolbarHeight
            color: root.toolbarFill

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: root.dividerFill
            }

            Item {
                id: toolbarRow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: root.toolbarPaddingX
                anchors.rightMargin: root.toolbarPaddingX
                anchors.verticalCenter: parent.verticalCenter
                height: actions.height

                LogToolbar {
                    id: searchBar

                    anchors.left: parent.left
                    anchors.right: actions.left
                    anchors.rightMargin: root.toolbarGap
                    anchors.verticalCenter: parent.verticalCenter
                    placeholder: root.tr("logs.toolbar.searchPlaceholder")
                    levelOptions: root.levelOptions()
                    searchText: root.logs.searchText
                    levelFilter: root.logs.levelFilter
                    onSearchTextChanged: root.logs.searchText = searchText
                    onLevelFilterChanged: root.logs.levelFilter = levelFilter
                }

                Row {
                    id: actions

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.actionGap

                    LogIconButton {
                        icon: root.copied ? "check" : "content_copy"
                        onClicked: {
                            root.logs.copyFiltered()
                            root.copied = true
                            copyTimer.restart()
                        }
                    }

                    LogIconButton {
                        icon: "download"
                        onClicked: exportDialog.open()
                    }

                    LogIconButton {
                        icon: "delete_sweep"
                        danger: true
                        onClicked: root.logs.clearAll()
                    }
                }
            }
        }

        Timer {
            id: copyTimer

            interval: root.copyFeedbackMs
            onTriggered: root.copied = false
        }

        Item {
            id: status

            anchors.top: toolbar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: statusFlow.implicitHeight + root.statusPaddingY * 2

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: root.statusDividerFill
            }

            Flow {
                id: statusFlow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: root.statusPaddingX
                anchors.rightMargin: root.statusPaddingX
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.statusGap

                Text {
                    text: root.logs.count + " entries"
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.statusSize
                    font.weight: Font.DemiBold
                }

                Text {
                    visible: !root.logs.showBackend || !root.logs.showFrontend || !root.logs.showWallpaper
                    text: "· filtered by source"
                    color: Theme.textMuted
                    opacity: root.statusMutedOpacity
                    font.family: Theme.fontFamily
                    font.pixelSize: root.statusSize
                }

                Text {
                    visible: root.logs.levelFilter !== "all"
                    text: "· level: " + root.logs.levelFilter
                    color: Theme.textMuted
                    opacity: root.statusMutedOpacity
                    font.family: Theme.fontFamily
                    font.pixelSize: root.statusSize
                }

                Text {
                    visible: root.logs.searchText !== ""
                    text: "· search: “" + root.logs.searchText + "”"
                    color: Theme.textMuted
                    opacity: root.statusMutedOpacity
                    font.family: Theme.fontFamily
                    font.pixelSize: root.statusSize
                }
            }
        }

        ListView {
            id: list

            readonly property real viewportWidth: width - leftMargin - rightMargin

            anchors.top: status.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            clip: true
            model: root.logs
            topMargin: root.listMarginY
            bottomMargin: root.listMarginY
            leftMargin: root.listMarginX
            rightMargin: root.listMarginX
            contentWidth: root.logs.wrapText ? width : Math.max(width, root.longestRow + leftMargin + rightMargin)
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalAndVerticalFlick

            delegate: LogLine {
                wrapText: root.logs.wrapText
                searchText: root.logs.searchText
                viewportWidth: list.viewportWidth
                onNeededWidthChanged: root.scheduleMeasure()
            }

            onCountChanged: {
                root.scheduleMeasure()
                if (root.autoScroll)
                    Qt.callLater(list.positionViewAtEnd)
            }

            onContentYChanged: {
                root.autoScroll = root.atBottom()
                root.scheduleMeasure()
            }
        }

        SmoothWheelScroll {
            flickable: list
        }

        AppScrollBar {
            anchors.top: list.top
            anchors.bottom: list.bottom
            anchors.right: parent.right
            flickable: list
        }

        Column {
            id: emptyState

            anchors.centerIn: list
            spacing: root.emptyGap
            width: root.emptyWidth
            opacity: root.emptyOpacity
            visible: root.logs.count === 0

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "view_week"
                size: root.emptyIconSize
                color: Theme.textMuted
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.allSourcesHidden ? root.tr("logs.viewer.allHidden") : "No logs match filters."
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.emptyTitleSize
                font.weight: Font.DemiBold
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: root.allSourcesHidden ? root.tr("logs.viewer.allHiddenDesc") : "Try adjusting source pills, level or search."
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.emptyDescriptionSize
            }
        }

        Rectangle {
            id: scrollBottom

            readonly property int restY: box.height - root.scrollButtonBottomInset - root.scrollButtonSize

            x: box.width - root.scrollButtonRightInset - root.scrollButtonSize
            y: root.scrollButtonShown ? restY : restY + root.scrollButtonFlyDistance
            width: root.scrollButtonSize
            height: root.scrollButtonSize
            radius: width / 2
            opacity: root.scrollButtonShown ? 1 : 0
            visible: opacity > 0
            color: hover.hovered ? Theme.btnPrimaryHoverBg : Theme.btnPrimaryBg
            border.width: 1
            border.color: root.scrollButtonBorder

            Behavior on y {
                NumberAnimation {
                    duration: root.scrollButtonFadeMs
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: root.scrollButtonFadeMs
                }
            }

            HoverHandler {
                id: hover

                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                onTapped: root.forceScrollToBottom()
            }

            Icon {
                anchors.centerIn: parent
                name: "arrow_downward"
                size: root.scrollButtonIconSize
                color: Theme.textColor
            }
        }
    }

    FileDialog {
        id: exportDialog

        fileMode: FileDialog.SaveFile
        defaultSuffix: "txt"
        onAccepted: root.logs.exportFiltered(selectedFile)
    }
}
