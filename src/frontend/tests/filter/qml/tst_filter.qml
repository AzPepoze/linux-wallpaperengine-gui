import QtQuick
import QtTest
import LwpeGui.Features.Filter

TestCase {
    id: suite

    name: "Filter"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    // ============================
    // Config
    // ============================
    readonly property int panelWidth: 400
    readonly property int panelHeight: 700
    readonly property int initialCount: 4

    // ============================
    // State
    // ============================
    property var panel: null

    Item {
        id: stage

        anchors.fill: parent
    }

    // ============================
    // Helpers
    // ============================
    function findByObjectName(item, name) {
        if (item.objectName === name)
            return item
        for (const child of item.children) {
            const found = findByObjectName(child, name)
            if (found)
                return found
        }
        return null
    }

    function findByLabel(item, text) {
        if (item.label === text)
            return item
        for (const child of item.children) {
            const found = findByLabel(child, text)
            if (found)
                return found
        }
        return null
    }

    function tag(categoryKey, item) {
        return findByObjectName(suite.panel, "filterTag-" + categoryKey + "-" + item)
    }

    function category(key) {
        return findByObjectName(suite.panel, "filterCategory-" + key)
    }

    // Scrolls the enclosing Flickable so the item is inside the window before clicking.
    function tap(item) {
        let flick = item.parent
        while (flick && flick.contentY === undefined)
            flick = flick.parent
        if (flick) {
            const top = item.mapToItem(flick.contentItem, 0, 0).y
            flick.contentY = Math.max(0, top - (flick.height - item.height) / 2)
        }
        mouseClick(item)
    }

    function resetFilters() {
        ctxLibrary.reset()
    }

    // ============================
    // Setup
    // ============================
    function init() {
        suite.panel = Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Features.Filter; FilterPanel { width: ' + suite.panelWidth
                + '; height: ' + suite.panelHeight + '; filterModel: ctxLibrary; i18n: ctxI18n }',
            stage, "dynPanel")
        verify(suite.panel !== null)
        suite.resetFilters()
    }

    function cleanup() {
        if (suite.panel)
            suite.panel.destroy()
        suite.panel = null
    }

    // ============================
    // Tests
    // ============================
    function test_toggling_tag_filters_count() {
        compare(ctxLibrary.count, suite.initialCount)
        const nature = suite.tag("tags", "Nature")
        verify(nature !== null)
        verify(nature.active)

        tap(nature)
        tryCompare(ctxLibrary, "count", suite.initialCount - 1)
        verify(!ctxLibrary.filters.tags.Nature)
        verify(!nature.active)

        tap(nature)
        tryCompare(ctxLibrary, "count", suite.initialCount)
        verify(ctxLibrary.filters.tags.Nature)
    }

    function test_reset_restores_defaults_and_count() {
        tap(suite.tag("tags", "Nature"))
        tryCompare(ctxLibrary, "count", suite.initialCount - 1)

        const reset = findByLabel(suite.panel, "Reset")
        verify(reset !== null)
        tap(reset)
        tryCompare(ctxLibrary, "count", suite.initialCount)
        compare(JSON.stringify(ctxLibrary.filters), JSON.stringify(ctxLibrary.defaults))
    }

    function test_category_none_clears_its_tags() {
        const genre = suite.category("tags")
        verify(genre !== null)
        const none = findByLabel(genre, "None")
        verify(none !== null)
        tap(none)
        tryCompare(suite.tag("tags", "Nature"), "active", false)
        verify(genre.expanded)
    }

    function test_category_header_collapses() {
        const genre = suite.category("tags")
        verify(genre !== null)
        verify(genre.expanded)
        const open = genre.height
        mouseClick(genre, 30, 10)
        verify(!genre.expanded)
        tryVerify(() => genre.height < open)
        mouseClick(genre, 30, 10)
        verify(genre.expanded)
    }

    function test_resolution_groups_render() {
        verify(suite.tag("resolutiontags", "1920 x 1080") !== null)
        verify(findByObjectName(suite.panel, "filterTag-Ultrawide-Ultrawide 2560 x 1080") !== null)
        verify(findByObjectName(suite.panel, "filterTag-Portrait Monitor / Phone-Portrait 720 x 1280") !== null)
    }

    function test_search_tags_for_workshop() {
        compare(suite.panel.requiredTags.length, 0)
        compare(suite.panel.excludedTags.join(","), "Questionable,Mature")

        tap(suite.tag("sourcetags", "Local"))
        tryVerify(() => suite.panel.requiredTags.join(",") === "Workshop")
        compare(suite.panel.excludedTags.join(","), "Questionable,Mature")
    }
}
