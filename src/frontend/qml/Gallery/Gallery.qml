import QtQuick
import QtQuick.Layouts
import LwpeGui.Theme
import LwpeGui.Controls

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int pagePadding: 24
    readonly property int sectionGap: 28
    readonly property int rowGap: 12
    readonly property int gridCount: 240
    readonly property int gridItemWidth: 120
    readonly property int gridItemHeight: 80
    readonly property int statusPreviewHeight: 280

    // ============================
    // State
    // ============================
    property var gridItems: []
    property var menuItems: [
        { label: "Rename", icon: "edit", action: () => {} },
        { divider: true },
        { label: "Remove", icon: "delete", danger: true, action: () => {} },
        { label: "Disabled", disabled: true },
        { label: "More", icon: "more_horiz", subMenu: [ { label: "Sub item" }, { label: "Another" } ] }
    ]

    // ============================
    // Helpers
    // ============================
    function buildGridItems() {
        const items = []
        for (let i = 0; i < root.gridCount; ++i)
            items.push(i)
        root.gridItems = items
    }

    // ============================
    // Main logic
    // ============================
    color: Theme.bgApp
    Component.onCompleted: root.buildGridItems()

    Flickable {
        id: page

        anchors.fill: parent
        contentWidth: width
        contentHeight: pageColumn.implicitHeight + root.pagePadding * 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: pageColumn

            x: root.pagePadding
            y: root.pagePadding
            width: page.width - root.pagePadding * 2
            spacing: root.sectionGap

            Text {
                text: "Controls gallery"
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: 22
                font.weight: Font.Bold
            }

            Column {
                width: parent.width
                spacing: root.rowGap

                Text { text: "Button"; color: Theme.textMuted; font.pixelSize: 13 }
                Row {
                    spacing: root.rowGap
                    Button { variant: "primary"; Text { text: "Primary"; color: Theme.btnPrimaryText } }
                    Button { variant: "secondary"; Text { text: "Secondary"; color: Theme.btnPrimaryText } }
                    Button { variant: "ghost"; Text { text: "Ghost"; color: Theme.btnPrimaryText } }
                    Button { variant: "danger"; Text { text: "Danger"; color: Theme.btnPrimaryText } }
                    Button { variant: "primary"; enabled: false; Text { text: "Disabled"; color: Theme.btnPrimaryText } }
                    Refresh { }
                }
            }

            Row {
                spacing: root.rowGap

                Toggle { checked: true }
                Toggle { checked: false }
                ToggleButton { label: "Checked"; checked: true }
                ToggleButton { label: "Unchecked"; iconName: "tune" }
                SidebarToggle { }
                ViewToggle { viewMode: "grid" }
                ViewToggle { viewMode: "list" }
            }

            Row {
                spacing: root.rowGap

                Select {
                    width: 260
                    value: "b"
                    options: [ { value: "a", label: "Option A" }, { value: "b", label: "Option B" } ]
                }
                Input { width: 240; placeholderText: "Text input" }
                Input { width: 160; type: "number"; text: "42" }
            }

            Range {
                width: 480
                from: 0
                to: 100
                value: 35
            }

            SettingItem {
                width: parent.width
                label: "Setting with toggle"
                description: "Description text for the setting."
                controls: [ Toggle { checked: true } ]
            }

            SettingItem {
                width: parent.width
                vertical: true
                label: "Vertical setting"
                description: "Controls below the text."
                controls: [ Range { width: 300; value: 50 } ]
            }

            Collapse {
                width: parent.width
                title: "Collapse open"
                expanded: true
                contentItems: [ Text { text: "Collapse body"; color: Theme.textColor; font.pixelSize: 14 } ]
            }

            Collapse {
                width: parent.width
                title: "Collapse closed"
                expanded: false
            }

            Item {
                width: parent.width
                height: root.statusPreviewHeight

                StatusState {
                    anchors.centerIn: parent
                    severity: "info"
                    icon: "wallpaper"
                    title: "No wallpapers"
                    message: "Add a folder to get started."
                    actionText: "Add folder"
                }
            }

            CopyableCode { code: "linux-wallpaperengine --help" }

            ListEditor {
                width: 480
                label: "Items"
                items: ["first", "second"]
            }

            PathListEditor {
                width: 480
                label: "Search paths"
                items: ["/music", "/videos"]
            }

            ColorPicker {
                width: 260
                value: "0.000 0.482 1.000"
                swatches: [ [255, 0, 0], [0, 123, 255], [40, 167, 69] ]
            }

            Browse {
                width: 480
                dir: true
                placeholder: "Choose a folder"
            }

            Rectangle {
                id: gridFrame

                width: parent.width
                height: 400
                radius: Theme.radiusLg
                color: Theme.bgSurface
                clip: true

                VirtualGrid {
                    anchors.fill: parent
                    model: root.gridItems
                    itemWidth: root.gridItemWidth
                    itemHeight: root.gridItemHeight
                    gap: 10
                    padding: 10
                    edgeFade: true
                    delegate: Rectangle {
                        required property var modelData
                        width: root.gridItemWidth
                        height: root.gridItemHeight
                        radius: Theme.radiusMd
                        color: Theme.bgSurfaceHover

                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData
                            color: Theme.textColor
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 300
                radius: Theme.radiusLg
                color: Theme.bgSurface

                VirtualList {
                    anchors.fill: parent
                    model: root.gridItems.slice(0, 50)
                    itemHeight: 40
                    gap: 6
                    padding: 10
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width - 20
                        height: 40
                        radius: Theme.radiusMd
                        color: Theme.bgSurfaceHover

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 12
                            text: "Row " + parent.modelData
                            color: Theme.textColor
                        }
                    }
                }
            }

            Button {
                variant: "primary"
                onClicked: contextMenu.show(60, 60, root.menuItems, "Wallpaper")
                Text { text: "Open context menu"; color: Theme.btnPrimaryText }
            }

            Button {
                variant: "secondary"
                onClicked: ToastManager.show("Saved settings", "success")
                Text { text: "Show toast"; color: Theme.btnPrimaryText }
            }

            Button {
                variant: "ghost"
                onClicked: ApplyToastManager.show("Settings applied", "success")
                Text { text: "Show apply notice"; color: Theme.btnPrimaryText }
            }

            Item {
                width: 1
                height: 180
            }
        }
    }

    ContextMenu {
        id: contextMenu
    }

    Column {
        id: toastColumn

        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.pagePadding
        spacing: root.rowGap

        Repeater {
            model: ToastManager.model

            Toast {
                required property int toastId
                required property string message
                required property string type
                required property int duration
                required property int remaining
                required property bool paused

                toastId: toastId
                message: message
                type: type
                duration: duration
                remaining: remaining
                paused: paused
            }
        }
    }

    ApplyToast {
        id: applyToast

        parent: root
    }
}
