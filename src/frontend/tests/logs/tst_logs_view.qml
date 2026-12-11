import QtQuick
import QtTest
import LwpeGui.Features.Logs

TestCase {
    id: suite

    name: "LogsView"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    LogsView {
        id: view

        width: suite.width
        height: suite.height
        logs: testLogs
    }

    function init() {
        testLogs.showBackend = true
        testLogs.showFrontend = true
        testLogs.showWallpaper = true
        testLogs.levelFilter = "all"
        testLogs.searchText = ""
    }

    function test_instantiatesWithSeededLogs() {
        verify(view !== null)
        compare(testLogs.count, 3)
        compare(testLogs.backendCount, 1)
        compare(testLogs.frontendCount, 1)
        compare(testLogs.wallpaperCount, 1)
    }

    function test_sourceToggleHidesRows() {
        testLogs.showFrontend = false
        compare(testLogs.count, 2)
    }

    function test_levelFilterKeepsErrorsOnly() {
        testLogs.levelFilter = "error"
        compare(testLogs.count, 1)
    }

    function test_searchFiltersRows() {
        testLogs.searchText = "applied"
        compare(testLogs.count, 1)
    }

    function badgeTexts() {
        const found = []
        const stack = [view]
        while (stack.length > 0) {
            const item = stack.shift()
            if (item.objectName === "logBadgeText")
                found.push(item)
            for (const child of item.children)
                stack.push(child)
        }
        return found
    }

    function test_everyRowShowsCategoryBadge() {
        const badges = suite.badgeTexts()
        compare(badges.length, 3)
        for (const badge of badges)
            verify(badge.text.length > 0, "badge text must be non-empty")
        verify(badges.some(badge => badge.text === "Backend"), "warning row must show Backend badge")
        verify(badges.some(badge => badge.text === "Frontend"), "error row must show Frontend badge")
        verify(badges.some(badge => badge.text === "Wallpaper"), "wallpaper row must show Wallpaper badge")
    }

    function test_badgeColourDependsOnCategory() {
        const badges = suite.badgeTexts()
        const backend = badges.find(badge => badge.text === "Backend")
        const frontend = badges.find(badge => badge.text === "Frontend")
        verify(backend !== undefined && frontend !== undefined)
        verify(backend.parent.color !== frontend.parent.color, "different categories must not share badge colour")
        verify(backend.parent.color.a > 0, "badge fill must be visible")
    }

    function test_scrollButtonHiddenWhileAutoScrolling() {
        compare(view.autoScroll, true)
        compare(view.scrollButtonShown, false)
    }

    function test_usesAppScrollBarsForBothAxes() {
        const vertical = findChild(view, "verticalBar")
        const horizontal = findChild(view, "horizontalBar")
        verify(vertical !== null, "vertical scrollbar should exist")
        verify(horizontal !== null, "horizontal scrollbar should exist")
        compare(vertical.orientation, Qt.Vertical)
        compare(horizontal.orientation, Qt.Horizontal)
        compare(vertical.thickness, view.logScrollbarSize)
        compare(horizontal.thickness, view.logScrollbarSize)
    }
}
