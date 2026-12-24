import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int paddingX: 15
    readonly property int paddingY: 10
    readonly property int gap: 8
    readonly property int buttonPadding: 8
    readonly property int displayButtonPaddingX: 10
    readonly property int buttonRadius: 10
    readonly property int sortWidth: 160
    readonly property int searchMinWidth: 180
    readonly property var sortKeys: [
        { value: "date-desc", key: "wallpaper.sort.dateDesc" },
        { value: "date-asc", key: "wallpaper.sort.dateAsc" },
        { value: "name-asc", key: "wallpaper.sort.nameAsc" },
        { value: "name-desc", key: "wallpaper.sort.nameDesc" }
    ]

    // ============================
    // Inputs
    // ============================
    required property var i18n
    property string activeTitle: ""
    property string viewMode: "grid"
    property string sortMethod: "date-desc"
    property string searchText: ""
    property bool showFilterPanel: false
    property bool showPlaylistManager: false
    property bool showDisplayManager: false
    property bool sidebarOpen: false

    signal refreshRequested()
    signal searchSubmitted(string text)
    signal sortRequested(string method)
    signal viewModeRequested(string mode)
    signal sidebarToggled(bool open)
    signal playlistToggled(bool open)
    signal filterToggled(bool open)
    signal displayToggled(bool open)

    // ============================
    // Main logic
    // ============================
    implicitHeight: wrapRow.implicitHeight + 2 * root.paddingY
    radius: 20
    color: Theme.topBarBg

    function sortOptions() {
        void root.i18n.revision;
        return root.sortKeys.map(option => ({ value: option.value, label: root.i18n.t(option.key) }));
    }

    WrapRow {
        id: wrapRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.paddingX
        anchors.rightMargin: root.paddingX
        anchors.topMargin: root.paddingY
        spacing: root.gap
        flexibleItem: statusSearch
        flexibleMinWidth: root.searchMinWidth
        groups: [[playlistButton, filterButton, statusSearch, displayButton], [sortSelect, refreshButton, viewToggle, sidebarToggle]]

        Button {
            id: playlistButton

            height: Theme.toolbarControlHeight
            leftPadding: root.buttonPadding
            rightPadding: root.buttonPadding
            topPadding: root.buttonPadding
            bottomPadding: root.buttonPadding
            radius: root.buttonRadius
            variant: root.showPlaylistManager ? "primary" : "secondary"
            onClicked: root.playlistToggled(!root.showPlaylistManager)

            Icon { name: "featured_play_list"; size: 20; color: playlistButton.labelColor }
            Text { text: Strings.tr(root.i18n, "wallpaper.toolbar.playlist"); color: playlistButton.labelColor; font.family: Theme.fontFamily; font.pixelSize: playlistButton.labelSize; font.weight: Font.DemiBold }
        }

        Button {
            id: filterButton

            height: Theme.toolbarControlHeight
            leftPadding: root.buttonPadding
            rightPadding: root.buttonPadding
            topPadding: root.buttonPadding
            bottomPadding: root.buttonPadding
            radius: root.buttonRadius
            variant: root.showFilterPanel ? "primary" : "secondary"
            onClicked: root.filterToggled(!root.showFilterPanel)

            Icon { name: "filter_list"; size: 20; color: filterButton.labelColor }
            Text { text: Strings.tr(root.i18n, "wallpaper.toolbar.filter"); color: filterButton.labelColor; font.family: Theme.fontFamily; font.pixelSize: filterButton.labelSize; font.weight: Font.DemiBold }
        }

        StatusSearch {
            id: statusSearch

            height: Theme.toolbarControlHeight
            i18n: root.i18n
            activeTitle: root.activeTitle
            searchText: root.searchText
            onSearchSubmitted: (text) => root.searchSubmitted(text)
        }

        Button {
            id: displayButton

            height: Theme.toolbarControlHeight
            leftPadding: root.displayButtonPaddingX
            rightPadding: root.displayButtonPaddingX
            topPadding: root.buttonPadding
            bottomPadding: root.buttonPadding
            radius: root.buttonRadius
            variant: root.showDisplayManager ? "primary" : "secondary"
            onClicked: root.displayToggled(!root.showDisplayManager)

            Icon { name: "monitor"; size: 18; color: displayButton.labelColor }
            Text { text: Strings.tr(root.i18n, "wallpaper.toolbar.displayBtn"); color: displayButton.labelColor; font.family: Theme.fontFamily; font.pixelSize: displayButton.labelSize; font.weight: Font.DemiBold }
        }

        Select {
            id: sortSelect

            width: root.sortWidth
            height: Theme.toolbarControlHeight
            value: root.sortMethod
            options: root.sortOptions()
            onChanged: (value) => root.sortRequested(value)
        }

        Refresh {
            id: refreshButton

            height: Theme.toolbarControlHeight
            onRefreshRequested: root.refreshRequested()
        }

        ViewToggle {
            id: viewToggle

            viewMode: root.viewMode
            onViewModeChanged: root.viewModeRequested(viewToggle.viewMode)
        }

        SidebarToggle {
            id: sidebarToggle

            checked: root.sidebarOpen
            onToggled: root.sidebarToggled(checked)
        }
    }
}
