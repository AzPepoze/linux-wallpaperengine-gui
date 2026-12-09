import QtQuick
import Wpe.Controls
import Wpe.Theme
import Wpe.Layout
import "../Wallpaper/Format.js" as Format

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    required property var controller
    readonly property int paddingX: 15
    readonly property int paddingY: 10
    readonly property int rowHeight: Theme.toolbarControlHeight
    readonly property int actionGap: 12
    readonly property int groupGap: 20
    readonly property int labelGap: 8
    readonly property int statusGap: 16
    readonly property int toggleGap: 8
    readonly property int statusMarginRight: 10
    readonly property int viewToggleMarginRight: 10
    readonly property int searchWidth: 300
    readonly property int searchMinWidth: 120
    readonly property int filterButtonPadding: 8
    readonly property int filterButtonRadius: 10
    readonly property int cornerRadius: 20
    readonly property real labelSize: 12
    readonly property real statusSize: 14
    readonly property real toggleLabelSize: 14
    readonly property real buttonTextSize: 14

    // ============================
    // Helpers
    // ============================
    function tr(key, params) {
        return root.controller.t(key, params)
    }

    function sortOptions() {
        return [
            { label: root.tr("workshop.controls.sortTrend"), value: "13" },
            { label: root.tr("workshop.controls.sortRecent"), value: "1" },
            { label: root.tr("workshop.controls.sortPopular"), value: "0" },
            { label: root.tr("workshop.controls.sortSubscriptions"), value: "12" },
            { label: root.tr("workshop.controls.sortVotedUp"), value: "10" },
            { label: root.tr("workshop.controls.sortLastUpdated"), value: "19" }
        ]
    }

    function itemTypeOptions() {
        return [
            { label: root.tr("workshop.controls.typeAll"), value: "13" },
            { label: root.tr("workshop.controls.typeItems"), value: "0" },
            { label: root.tr("workshop.controls.typeCollections"), value: "3" }
        ]
    }

    function pageSizeOptions() {
        return [
            { label: root.tr("workshop.controls.page50"), value: "50" },
            { label: root.tr("workshop.controls.page100"), value: "100" },
            { label: root.tr("workshop.controls.page150"), value: "150" },
            { label: root.tr("workshop.controls.page200"), value: "200" }
        ]
    }

    function itemsFound(count) {
        return root.tr("workshop.controls.itemsFound", { count: Format.localeNumber(count) })
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: toolbar.height + root.paddingY * 2
    height: implicitHeight
    color: Theme.topBarBg
    radius: root.cornerRadius

    Shortcut {
        sequence: "Ctrl+F"
        context: Qt.ApplicationShortcut
        onActivated: {
            searchInput.forceActiveFocus()
            searchInput.selectAll()
        }
    }

    Item {
        id: toolbar

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.paddingX
        anchors.rightMargin: root.paddingX
        anchors.topMargin: root.paddingY
        height: wrapped ? root.rowHeight * 2 + root.groupGap : root.rowHeight

        readonly property real actionsWidth: filterButton.implicitWidth + searchButton.implicitWidth + root.actionGap * 2
        readonly property real leftMinWidth: toolbar.actionsWidth + root.searchMinWidth
        readonly property real centerWidth: centerGroup.implicitWidth
        readonly property real rightWidth: rightGroup.implicitWidth
        readonly property bool wrapped: toolbar.leftMinWidth + toolbar.centerWidth + toolbar.rightWidth + root.groupGap * 2 > toolbar.width
        readonly property real centerX: Math.min((toolbar.width - toolbar.centerWidth) / 2, toolbar.width - toolbar.centerWidth - toolbar.rightWidth - root.groupGap)
        readonly property real leftMaxWidth: toolbar.wrapped ? toolbar.width - toolbar.centerWidth - root.groupGap : toolbar.centerX - root.groupGap
        readonly property real searchFieldWidth: Math.max(root.searchMinWidth, Math.min(root.searchWidth, toolbar.leftMaxWidth - toolbar.actionsWidth))

        Row {
            id: leftGroup

            height: root.rowHeight
            spacing: root.actionGap

            Button {
                id: filterButton

                anchors.verticalCenter: parent.verticalCenter
                height: root.rowHeight
                leftPadding: root.filterButtonPadding
                rightPadding: root.filterButtonPadding
                topPadding: root.filterButtonPadding
                bottomPadding: root.filterButtonPadding
                radius: root.filterButtonRadius
                variant: root.controller.showFilterPanel ? "primary" : "secondary"
                onClicked: root.controller.showFilterPanel = !root.controller.showFilterPanel

                Icon {
                    name: "filter_list"
                    size: 20
                    color: filterButton.labelColor
                }

                Text {
                    text: root.tr("workshop.controls.filter")
                    color: filterButton.labelColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.buttonTextSize
                    font.weight: Font.DemiBold
                }
            }

            Input {
                id: searchInput

                anchors.verticalCenter: parent.verticalCenter
                width: toolbar.searchFieldWidth
                height: root.rowHeight
                placeholderText: root.tr("workshop.controls.searchPlaceholder")
                text: root.controller.searchText
                onTextEdited: root.controller.searchText = text
                onAccepted: root.controller.search()
            }

            Button {
                id: searchButton

                anchors.verticalCenter: parent.verticalCenter
                height: root.rowHeight
                variant: "primary"
                enabled: !root.controller.searching
                onClicked: root.controller.search()

                Icon {
                    name: "search"
                    size: 20
                    color: Theme.btnPrimaryText
                }

                Text {
                    text: root.tr("workshop.controls.search")
                    color: Theme.btnPrimaryText
                    font.family: Theme.fontFamily
                    font.pixelSize: root.buttonTextSize
                    font.weight: Font.DemiBold
                }
            }
        }

        Row {
            id: centerGroup

            x: toolbar.wrapped ? leftGroup.width + root.groupGap : toolbar.centerX
            height: root.rowHeight
            spacing: root.groupGap

            Row {
                width: childrenRect.width
                height: root.rowHeight
                spacing: root.labelGap

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.tr("workshop.controls.sort")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: root.labelSize
                    font.weight: Font.Bold
                }

                Select {
                    height: root.rowHeight
                    value: root.controller.sortOrder
                    options: root.sortOptions()
                    onChanged: (newValue) => {
                        root.controller.sortOrder = newValue
                        root.controller.search()
                    }
                }
            }

            Row {
                width: childrenRect.width
                height: root.rowHeight
                spacing: root.labelGap

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.tr("workshop.controls.type")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: root.labelSize
                    font.weight: Font.Bold
                }

                Select {
                    height: root.rowHeight
                    value: root.controller.itemType
                    options: root.itemTypeOptions()
                    onChanged: (newValue) => {
                        root.controller.itemType = newValue
                        root.controller.search()
                    }
                }
            }

            Row {
                width: childrenRect.width
                height: root.rowHeight
                spacing: root.labelGap

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.tr("workshop.controls.page")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: root.labelSize
                    font.weight: Font.Bold
                }

                Select {
                    height: root.rowHeight
                    value: root.controller.pageSize
                    options: root.pageSizeOptions()
                    onChanged: (newValue) => {
                        root.controller.pageSize = newValue
                        root.controller.search()
                    }
                }
            }
        }

        Row {
            id: rightGroup

            x: toolbar.width - rightGroup.implicitWidth
            y: toolbar.wrapped ? root.rowHeight + root.groupGap : 0
            height: root.rowHeight
            spacing: root.statusGap

            Row {
                width: childrenRect.width
                height: root.rowHeight
                spacing: root.toggleGap

                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root.controller.infiniteScroll
                    onToggled: root.controller.infiniteScroll = checked
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.tr("workshop.controls.infinite")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: root.toggleLabelSize
                    font.weight: Font.Medium
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.controller.totalItems > 0
                leftPadding: 0
                rightPadding: root.statusMarginRight
                text: root.itemsFound(root.controller.totalItems)
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.statusSize
                font.weight: Font.Medium
            }

            ViewToggle {
                anchors.verticalCenter: parent.verticalCenter
                viewMode: root.controller.viewMode
                onViewModeChanged: root.controller.viewMode = viewMode
            }

            SidebarToggle {
                anchors.verticalCenter: parent.verticalCenter
                checked: !Navigation.sidebarHidden
                onToggled: Navigation.sidebarHidden = !checked
            }
        }
    }
}
