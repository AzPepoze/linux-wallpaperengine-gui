import QtQuick
import QtTest
import Wpe.Features.Logs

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
