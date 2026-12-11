import QtQuick
import LwpeGui.Controls
import "FilterCatalog.js" as Catalog
import "FilterQuery.js" as Query
import "../Wallpaper/Strings.js" as Strings

Collapse {
    id: root

    // ============================
    // Inputs
    // ============================
    required property var category
    required property var tags
    required property var i18n

    signal toggleRequested(string item)
    signal setItemsRequested(var items, bool state)

    // ============================
    // Main logic
    // ============================
    height: root.implicitHeight
    objectName: "filterCategory-" + root.category.internalKey
    title: Catalog.categoryTitle(root.i18n, root.category)
    expanded: true

    headerActions: [
        FilterButton {
            label: Strings.tr(root.i18n, "filter.ui.all")
            variant: "primary"
            onClicked: root.setItemsRequested(Query.categoryItems(root.category), true)
        },
        FilterButton {
            label: Strings.tr(root.i18n, "filter.ui.none")
            variant: "primary"
            onClicked: root.setItemsRequested(Query.categoryItems(root.category), false)
        }
    ]

    contentItems: [
        Repeater {
            model: root.category.items

            delegate: FilterItem {
                required property string modelData

                width: parent.width
                objectName: "filterTag-" + root.category.internalKey + "-" + modelData
                label: Catalog.itemLabel(root.i18n, root.category.internalKey, modelData)
                active: !!root.tags[modelData]
                onClicked: root.toggleRequested(modelData)
            }
        },
        Repeater {
            model: root.category.groups || []

            delegate: FilterGroupSection {
                required property var modelData
                required property int index

                width: parent.width
                group: modelData
                tags: root.tags
                i18n: root.i18n
                isLast: index === root.category.groups.length - 1
                onToggleRequested: (item) => root.toggleRequested(item)
                onSetItemsRequested: (items, state) => root.setItemsRequested(items, state)
            }
        }
    ]
}
