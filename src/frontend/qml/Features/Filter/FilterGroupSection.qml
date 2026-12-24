import QtQuick
import LwpeGui.Theme
import "FilterCatalog.js" as Catalog
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int headerPaddingX: 6
    readonly property int headerPaddingY: 4
    readonly property int headerMarginBottom: 4
    readonly property int actionsGap: 8
    readonly property int itemsGap: 2
    readonly property int separatorGap: 6
    readonly property int separatorWidth: 1
    readonly property color separatorColor: Qt.rgba(1, 1, 1, 0.05)
    readonly property int titleSize: 14

    // ============================
    // Inputs
    // ============================
    required property var group
    required property var tags
    required property var i18n
    property bool isLast: false

    signal toggleRequested(string item)
    signal setItemsRequested(var items, bool state)

    // ============================
    // Main logic
    // ============================
    implicitHeight: body.implicitHeight + (root.isLast ? 0 : root.separatorGap * 2 + root.separatorWidth)
    height: root.implicitHeight

    Column {
        id: body

        width: root.width
        spacing: root.headerMarginBottom

        Item {
            id: header

            width: body.width
            height: Math.max(title.implicitHeight, actions.implicitHeight) + root.headerPaddingY * 2

            Text {
                id: title

                x: root.headerPaddingX
                anchors.verticalCenter: parent.verticalCenter
                text: Catalog.groupTitle(root.i18n, root.group)
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.titleSize
                font.weight: Font.Bold
            }

            Row {
                id: actions

                anchors.right: parent.right
                anchors.rightMargin: root.headerPaddingX
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.actionsGap

                FilterButton {
                    label: Strings.tr(root.i18n, "filter.ui.all")
                    variant: "primary"
                    onClicked: root.setItemsRequested(root.group.items, true)
                }

                FilterButton {
                    label: Strings.tr(root.i18n, "filter.ui.none")
                    variant: "primary"
                    onClicked: root.setItemsRequested(root.group.items, false)
                }
            }
        }

        Column {
            id: items

            width: body.width
            spacing: root.itemsGap

            Repeater {
                model: root.group.items

                delegate: FilterItem {
                    required property string modelData

                    width: items.width
                    objectName: "filterTag-" + root.group.name + "-" + modelData
                    label: Catalog.groupItemLabel(root.i18n, modelData)
                    active: !!root.tags[modelData]
                    onClicked: root.toggleRequested(modelData)
                }
            }
        }
    }

    Rectangle {
        visible: !root.isLast
        y: body.height + root.separatorGap
        width: root.width
        height: root.separatorWidth
        color: root.separatorColor
    }
}
