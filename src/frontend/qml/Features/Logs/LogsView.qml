import QtQuick
import QtQuick.Effects
import QtQuick.Controls
import QtQuick.Dialogs
import LwpeGui.Controls
import LwpeGui.Theme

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
    readonly property int clearLabelSize: 14
    readonly property int toggleLabelSize: 14
    readonly property int toggleIconSize: 18
    readonly property int toggleGap: 8
    readonly property int togglePaddingX: 14
    readonly property color clearHoverBorder: Theme.errorBorder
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
    readonly property int statusSize: 12
    readonly property real statusMutedOpacity: 0.8
    readonly property int listMarginX: 6
    readonly property int listMarginY: 12
    readonly property int autoScrollThreshold: 50
    readonly property int copyFeedbackMs: 2000
    readonly property int dragScrollMs: 40
    readonly property int dragScrollMinStep: 4
    readonly property int dragScrollMaxStep: 40
    readonly property int scrollButtonSize: 32
    readonly property int scrollButtonRightInset: 6
    readonly property int scrollButtonBottomInset: 12
    readonly property int scrollButtonIconSize: 18
    readonly property int scrollButtonFlyDistance: 15
    readonly property int scrollButtonFadeMs: 250
    readonly property int logScrollbarSize: 8
    readonly property color scrollButtonBorder: Qt.rgba(1, 1, 1, 0.15)

    // ============================
    // State
    // ============================
    property bool autoScroll: true
    property bool copied: false
    property real longestRow: 0
    property int anchorRow: -1
    property int anchorPos: 0
    property int cursorRow: -1
    property int cursorPos: 0
    property bool dragging: false
    property real dragX: 0
    property real dragY: 0

    readonly property bool allSourcesHidden: !root.logs.showBackend && !root.logs.showFrontend && !root.logs.showWallpaper
    readonly property bool scrollButtonShown: !root.autoScroll && root.logs.count > 0
    readonly property bool hasAnchor: root.anchorRow >= 0
    readonly property bool anchorAtCursor: root.anchorRow === root.cursorRow && root.anchorPos === root.cursorPos
    readonly property bool hasSelection: root.hasAnchor && !root.anchorAtCursor
    readonly property bool sameRow: root.anchorRow === root.cursorRow
    readonly property bool anchorRowBeforeCursor: root.anchorRow < root.cursorRow
    readonly property bool anchorPosNotAfterCursor: root.anchorPos <= root.cursorPos
    readonly property bool selectionForward: root.anchorRowBeforeCursor || (root.sameRow && root.anchorPosNotAfterCursor)
    readonly property int selectionStartRow: root.selectionForward ? root.anchorRow : root.cursorRow
    readonly property int selectionStartPos: root.selectionForward ? root.anchorPos : root.cursorPos
    readonly property int selectionEndRow: root.selectionForward ? root.cursorRow : root.anchorRow
    readonly property int selectionEndPos: root.selectionForward ? root.cursorPos : root.anchorPos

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

    function clearSelection() {
        root.anchorRow = -1
        root.anchorPos = 0
        root.cursorRow = -1
        root.cursorPos = 0
    }

    function delegateAt(row) {
        for (let i = 0; i < list.contentItem.children.length; ++i) {
            const item = list.contentItem.children[i]
            if (item.index === row)
                return item
        }
        return null
    }

    function rowLength(row) {
        const item = root.delegateAt(row)
        return item ? item.messageEdit.length : 0
    }

    function rowAtY(y) {
        const visibleY = Math.max(list.contentY, Math.min(y, list.contentY + list.height - 1))
        const row = list.indexAt(list.leftMargin, visibleY)
        if (row >= 0)
            return row
        return visibleY < list.topMargin ? 0 : list.count - 1
    }

    function contentPoint(x, y) {
        return selectArea.mapToItem(list.contentItem, x, y)
    }

    function hitAt(x, y) {
        const point = root.contentPoint(x, y)
        const row = root.rowAtY(point.y)
        const item = root.delegateAt(row)
        if (!item)
            return { row: row, pos: 0 }
        const textPoint = item.messageEdit.mapFromItem(list.contentItem, point.x, point.y)
        const pos = textPoint.x < 0 ? 0 : item.messageEdit.positionAt(textPoint.x, textPoint.y)
        return { row: row, pos: pos }
    }

    function dragScrollDirection() {
        if (root.dragY < 0)
            return -1
        if (root.dragY > selectArea.height)
            return 1
        return 0
    }

    function scrollDragStep() {
        const direction = root.dragScrollDirection()
        if (direction === 0)
            return
        const outside = direction < 0 ? -root.dragY : root.dragY - selectArea.height
        const step = Math.min(root.dragScrollMaxStep, root.dragScrollMinStep + outside / 2)
        const minY = list.originY - list.topMargin
        const maxY = Math.max(minY, list.originY + list.contentHeight + list.bottomMargin - list.height)
        list.contentY = Math.max(minY, Math.min(maxY, list.contentY + direction * step))
        const hit = root.hitAt(root.dragX, root.dragY)
        root.cursorRow = hit.row
        root.cursorPos = hit.pos
    }

    function rowInRange(row, first, last) {
        return row >= first && row <= last
    }

    function shiftSelectionForInsert(first, last) {
        const count = last - first + 1
        if (root.anchorRow >= first)
            root.anchorRow += count
        if (root.cursorRow >= first)
            root.cursorRow += count
    }

    function shiftSelectionForRemove(first, last) {
        const count = last - first + 1
        if (root.rowInRange(root.anchorRow, first, last) || root.rowInRange(root.cursorRow, first, last)) {
            root.clearSelection()
            return
        }
        if (root.anchorRow > last)
            root.anchorRow -= count
        if (root.cursorRow > last)
            root.cursorRow -= count
    }

    function beginSelection(mouse) {
        const hit = root.hitAt(mouse.x, mouse.y)
        root.dragging = true
        root.dragX = mouse.x
        root.dragY = mouse.y
        if (!(mouse.modifiers & Qt.ShiftModifier) || root.anchorRow < 0) {
            root.anchorRow = hit.row
            root.anchorPos = hit.pos
        }
        root.cursorRow = hit.row
        root.cursorPos = hit.pos
    }

    function dragSelection(mouse) {
        if (!root.dragging)
            return
        const hit = root.hitAt(mouse.x, mouse.y)
        root.dragX = mouse.x
        root.dragY = mouse.y
        root.cursorRow = hit.row
        root.cursorPos = hit.pos
    }

    function endSelection() {
        root.dragging = false
    }

    function selectRowAt(mouse) {
        const row = root.hitAt(mouse.x, mouse.y).row
        root.anchorRow = row
        root.anchorPos = 0
        root.cursorRow = row
        root.cursorPos = root.rowLength(row)
    }

    function copySelection() {
        const text = root.logs.selectedText(
            root.selectionStartRow,
            root.selectionStartPos,
            root.selectionEndRow,
            root.selectionEndPos)
        root.logs.copyText(text)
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

        function onFiltersChanged() {
            root.scheduleMeasure()
            root.clearSelection()
        }
        function onWrapTextChanged() { root.scheduleMeasure() }
        function onModelReset() { root.clearSelection() }
        function onRowsInserted(modelIndex, first, last) { root.shiftSelectionForInsert(first, last) }
        function onRowsRemoved(modelIndex, first, last) { root.shiftSelectionForRemove(first, last) }
    }

    Rectangle {
        id: header

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.viewPadding
        height: headerFlow.implicitHeight + root.headerPaddingY * 2
        radius: root.headerRadius
        color: Theme.topBarBg

        Flow {
            id: headerFlow

            x: root.headerPaddingX
            y: root.headerPaddingY
            width: parent.width - root.headerPaddingX * 2
            spacing: root.headerItemGap

            Text {
                id: headerTitle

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
                        tooltip: root.tr("logs.toolbar.toggleBackground")
                        count: root.logs.backendCount
                        shown: root.logs.showBackend
                        onToggled: root.logs.showBackend = !root.logs.showBackend
                    }

                    LogSourceTab {
                        icon: "terminal"
                        label: root.tr("logs.viewer.uiLogs")
                        tooltip: root.tr("logs.toolbar.toggleUi")
                        count: root.logs.frontendCount
                        shown: root.logs.showFrontend
                        onToggled: root.logs.showFrontend = !root.logs.showFrontend
                    }

                    LogSourceTab {
                        icon: "wallpaper"
                        label: root.tr("logs.viewer.wallpaperLogs")
                        tooltip: root.tr("logs.toolbar.toggleWallpaper")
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
                    text: root.tr("logs.toolbar.wrapText")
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
                    label: root.tr("logs.toolbar.wrapText")
                    checked: root.logs.wrapText
                    onToggled: root.logs.wrapText = checked
                }
            }

            Item {
                id: headerSpacer

                width: Math.max(0, headerFlow.width - (headerTitle.width + tabsSwitcher.width + wrapToggle.width + clearButton.width) - headerFlow.spacing * 4)
                height: 1
                visible: width > 0
            }

            Rectangle {
                id: clearButton

                width: clearRow.implicitWidth + root.clearButtonPaddingX * 2
                height: root.clearButtonHeight
                radius: root.clearButtonRadius
                color: clearHover.hovered ? root.clearHoverFill : Theme.errorBgTranslucent
                border.width: 1
                border.color: clearHover.hovered ? root.clearHoverBorder : Theme.errorBorder
                activeFocusOnTab: true
                ToolTip.visible: clearHover.hovered
                ToolTip.text: root.tr("logs.toolbar.clearAllLogs")

                Behavior on color {
                    EasedColorAnimation {
                        duration: Theme.durationBase
                    }
                }

                Behavior on border.color {
                    EasedColorAnimation {
                        duration: Theme.durationBase
                    }
                }


                Row {
                    id: clearRow

                    anchors.centerIn: parent
                    spacing: root.clearButtonGap

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "delete"
                        size: root.clearIconSize
                        color: clearHover.hovered ? Theme.textColor : Theme.errorColor

                        Behavior on color {
                            EasedColorAnimation {
                                duration: Theme.durationBase
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.tr("logs.viewer.clearAll")
                        color: clearHover.hovered ? Theme.textColor : Theme.errorColor
                        font.family: Theme.fontFamily
                        font.pixelSize: root.clearLabelSize
                        font.weight: Font.DemiBold

                        Behavior on color {
                            EasedColorAnimation {
                                duration: Theme.durationBase
                            }
                        }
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
                        tooltip: root.tr("logs.toolbar.copyFiltered")
                        onClicked: {
                            root.logs.copyFiltered()
                            root.copied = true
                            copyTimer.restart()
                        }
                    }

                    LogIconButton {
                        icon: "download"
                        tooltip: root.tr("logs.toolbar.exportFiltered")
                        onClicked: exportDialog.open()
                    }

                    LogIconButton {
                        icon: "delete_sweep"
                        tooltip: root.tr("logs.viewer.clearAll")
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

        Timer {
            id: dragScrollTimer

            interval: root.dragScrollMs
            repeat: true
            running: root.dragging && root.dragScrollDirection() !== 0
            onTriggered: root.scrollDragStep()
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
                    text: root.tr("logs.status.entries", { count: root.logs.count })
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.statusSize
                    font.weight: Font.DemiBold
                }

                Text {
                    visible: !root.logs.showBackend || !root.logs.showFrontend || !root.logs.showWallpaper
                    text: root.tr("logs.status.filteredBySource")
                    color: Theme.textMuted
                    opacity: root.statusMutedOpacity
                    font.family: Theme.fontFamily
                    font.pixelSize: root.statusSize
                }

                Text {
                    visible: root.logs.levelFilter !== "all"
                    text: root.tr("logs.status.level", { level: root.logs.levelFilter })
                    color: Theme.textMuted
                    opacity: root.statusMutedOpacity
                    font.family: Theme.fontFamily
                    font.pixelSize: root.statusSize
                }

                Text {
                    visible: root.logs.searchText !== ""
                    text: root.tr("logs.status.search", { text: root.logs.searchText })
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
            interactive: false
            flickableDirection: Flickable.HorizontalAndVerticalFlick

            ScrollBar.vertical: AppScrollBar {
                objectName: "verticalBar"
                thickness: root.logScrollbarSize
                thumbColor: Qt.rgba(1, 1, 1, 0.08)
                thumbHoverColor: Qt.rgba(1, 1, 1, 0.18)
            }

            ScrollBar.horizontal: AppScrollBar {
                objectName: "horizontalBar"
                thickness: root.logScrollbarSize
                thumbColor: Qt.rgba(1, 1, 1, 0.08)
                thumbHoverColor: Qt.rgba(1, 1, 1, 0.18)
            }

            delegate: LogLine {
                wrapText: root.logs.wrapText
                searchText: root.logs.searchText
                viewportWidth: list.viewportWidth
                selectionStartRow: root.selectionStartRow
                selectionStartPos: root.selectionStartPos
                selectionEndRow: root.selectionEndRow
                selectionEndPos: root.selectionEndPos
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

        MouseArea {
            id: selectArea

            z: 1
            anchors.top: list.top
            anchors.left: list.left
            anchors.bottom: list.bottom
            anchors.right: list.right
            anchors.rightMargin: root.logScrollbarSize
            anchors.bottomMargin: root.logs.wrapText ? 0 : root.logScrollbarSize
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.IBeamCursor
            onPressed: (mouse) => root.beginSelection(mouse)
            onPositionChanged: (mouse) => root.dragSelection(mouse)
            onReleased: root.endSelection()
            onDoubleClicked: (mouse) => root.selectRowAt(mouse)
        }

        SmoothWheelScroll {
            flickable: list
        }

        StatusState {
            id: emptyState

            anchors.centerIn: list
            visible: root.logs.count === 0
            severity: "info"
            icon: "view_week"
            title: root.allSourcesHidden ? root.tr("logs.viewer.allHidden") : root.tr("logs.viewer.noFilterMatch")
            message: root.allSourcesHidden ? root.tr("logs.viewer.allHiddenDesc") : root.tr("logs.viewer.noFilterMatchHint")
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
            color: scrollBottomArea.containsMouse ? Theme.btnPrimaryHoverBg : Theme.btnPrimaryBg

            Behavior on color {
                EasedColorAnimation { duration: Theme.durationBase }
            }

            border.width: 1
            border.color: root.scrollButtonBorder
            activeFocusOnTab: true
            ToolTip.visible: scrollBottomArea.containsMouse
            ToolTip.text: root.tr("logs.toolbar.scrollToBottom")
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: scrollBottomArea.containsMouse ? Qt.rgba(0, 0, 0, 0.6) : Qt.rgba(0, 0, 0, 0.5)
                shadowBlur: 1
                blurMax: scrollBottomArea.containsMouse ? 16 : 12
                shadowHorizontalOffset: 0
                shadowVerticalOffset: scrollBottomArea.containsMouse ? 8 : 4
                shadowOpacity: 1
            }
            transformOrigin: Item.Center
            scale: scrollBottomArea.pressed ? 0.95 : (scrollBottomArea.containsMouse ? 1.08 : 1)

            Behavior on scale {
                NumberAnimation {
                    duration: root.scrollButtonFadeMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.springCurve
                }
            }

            Keys.onReturnPressed: root.forceScrollToBottom()
            Keys.onEnterPressed: root.forceScrollToBottom()
            Keys.onSpacePressed: root.forceScrollToBottom()

            Behavior on y {
                NumberAnimation {
                    duration: root.scrollButtonFadeMs
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on opacity {
                EasedAnimation {
                    duration: root.scrollButtonFadeMs
                }
            }

            MouseArea {
                id: scrollBottomArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.forceScrollToBottom()
            }

            Icon {
                anchors.centerIn: parent
                name: "arrow_downward"
                size: root.scrollButtonIconSize
                color: Theme.textColor
            }
        }
    }

    Shortcut {
        sequences: [StandardKey.Copy]
        enabled: root.hasSelection
        onActivated: root.copySelection()
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.hasSelection
        onActivated: root.clearSelection()
    }

    FileDialog {
        id: exportDialog

        fileMode: FileDialog.SaveFile
        defaultSuffix: "txt"
        onAccepted: root.logs.exportFiltered(selectedFile)
    }
}
