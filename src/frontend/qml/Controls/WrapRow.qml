import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property int spacing: Theme.toolbarGap
    property int rowSpacing: Theme.toolbarRowGap
    property bool spreadRows: false
    property Item flexibleItem: null
    property real flexibleMinWidth: 0
    property real flexibleMaxWidth: 0
    property var groups: []
    default property alias content: root.data

    // ============================
    // State
    // ============================
    property int rows: 0
    property real contentHeight: 0
    property var connectedItems: []

    onSpacingChanged: root.scheduleLayout()
    onRowSpacingChanged: root.scheduleLayout()
    onSpreadRowsChanged: root.scheduleLayout()
    onFlexibleItemChanged: root.scheduleLayout()
    onFlexibleMinWidthChanged: root.scheduleLayout()
    onFlexibleMaxWidthChanged: root.scheduleLayout()
    onWidthChanged: root.scheduleLayout()

    implicitHeight: root.contentHeight

    Timer {
        id: relayoutTimer

        interval: 0
        onTriggered: root.layout()
    }

    Component.onCompleted: root.layout()

    // ============================
    // Helpers
    // ============================
    function scheduleLayout() {
        relayoutTimer.restart()
    }

    function naturalWidth(item) {
        return item.width > 0 ? item.width : item.implicitWidth
    }

    function naturalHeight(item) {
        return item.height > 0 ? item.height : item.implicitHeight
    }

    function flexibleCapWidth() {
        return root.flexibleMaxWidth > 0 ? Math.max(root.flexibleMaxWidth, root.flexibleMinWidth) : Number.POSITIVE_INFINITY
    }

    function unitMinWidth(unit) {
        let width = 0
        for (let i = 0; i < unit.length; i++) {
            width += unit[i] === root.flexibleItem ? root.flexibleMinWidth : root.naturalWidth(unit[i])
            if (i > 0)
                width += root.spacing
        }
        return width
    }

    function connectItem(item) {
        if (root.connectedItems.indexOf(item) >= 0)
            return
        root.connectedItems.push(item)
        const handler = () => relayoutTimer.restart()
        item.implicitWidthChanged.connect(handler)
        item.implicitHeightChanged.connect(handler)
        item.widthChanged.connect(handler)
        item.visibleChanged.connect(handler)
    }

    function buildUnits(items) {
        const units = []
        const used = []
        for (let i = 0; i < items.length; i++) {
            const item = items[i]
            if (used.indexOf(item) >= 0)
                continue
            let group = null
            for (let g = 0; g < root.groups.length && group === null; g++) {
                if (root.groups[g].indexOf(item) >= 0)
                    group = root.groups[g]
            }
            if (group === null) {
                units.push([item])
                used.push(item)
            } else {
                const members = []
                for (let m = 0; m < items.length; m++) {
                    if (group.indexOf(items[m]) >= 0) {
                        members.push(items[m])
                        used.push(items[m])
                    }
                }
                units.push(members)
            }
        }
        return units
    }

    // ============================
    // Main logic
    // ============================
    function layout() {
        if (root.width <= 0)
            return

        const items = []
        for (let i = 0; i < root.children.length; i++) {
            const item = root.children[i]
            if (item.x !== undefined) {
                root.connectItem(item)
                if (item.visible)
                    items.push(item)
            }
        }

        const rowsList = []
        let current = []
        let currentWidth = 0

        function flushRow() {
            if (current.length > 0) {
                rowsList.push(current)
                current = []
                currentWidth = 0
            }
        }

        function placeUnit(unit) {
            const width = root.unitMinWidth(unit)
            if (current.length > 0 && currentWidth + root.spacing + width > root.width)
                flushRow()
            if (current.length === 0 && width > root.width && unit.length > 1) {
                for (let i = 0; i < unit.length; i++)
                    placeUnit([unit[i]])
                return
            }
            if (current.length > 0)
                currentWidth += root.spacing
            currentWidth += width
            current.push(unit)
        }

        const units = root.buildUnits(items)
        for (let i = 0; i < units.length; i++)
            placeUnit(units[i])
        flushRow()

        let y = 0
        for (let r = 0; r < rowsList.length; r++) {
            const rowItems = []
            for (let u = 0; u < rowsList[r].length; u++) {
                for (let i = 0; i < rowsList[r][u].length; i++)
                    rowItems.push(rowsList[r][u][i])
            }

            let fixedWidth = 0
            let rowHeight = 0
            let hasFlexible = false
            for (let i = 0; i < rowItems.length; i++) {
                const item = rowItems[i]
                if (item === root.flexibleItem)
                    hasFlexible = true
                else
                    fixedWidth += root.naturalWidth(item)
                rowHeight = Math.max(rowHeight, root.naturalHeight(item))
            }

            const gapsWidth = root.spacing * Math.max(0, rowItems.length - 1)
            let flexibleWidth = 0
            if (hasFlexible) {
                const available = root.width - fixedWidth - gapsWidth
                flexibleWidth = Math.max(root.flexibleMinWidth, Math.min(root.flexibleCapWidth(), available))
            }

            const usedWidth = fixedWidth + flexibleWidth + gapsWidth
            const extraGap = root.spreadRows && rowItems.length > 1 ? Math.max(0, (root.width - usedWidth) / (rowItems.length - 1)) : 0

            let x = 0
            for (let i = 0; i < rowItems.length; i++) {
                const item = rowItems[i]
                const width = item === root.flexibleItem ? flexibleWidth : root.naturalWidth(item)
                if (item === root.flexibleItem)
                    item.width = width
                item.x = x
                item.y = y + (rowHeight - root.naturalHeight(item)) / 2
                x += width + root.spacing + extraGap
            }
            y += rowHeight + root.rowSpacing
        }

        root.rows = rowsList.length
        root.contentHeight = rowsList.length > 0 ? y - root.rowSpacing : 0
    }
}
