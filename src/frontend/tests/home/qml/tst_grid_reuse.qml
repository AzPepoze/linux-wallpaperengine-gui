import QtQuick
import QtTest
import LwpeGui.Controls
import LwpeGui.Features.Wallpaper

TestCase {
    id: suite

    name: "GridReuse"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    // ============================
    // Config
    // ============================
    readonly property int itemCount: 196
    readonly property int gridWidth: 1200
    readonly property int gridHeight: 600
    readonly property int itemSize: 170
    readonly property int listItemHeight: 144
    readonly property int gap: 5
    readonly property int padding: 10
    readonly property int dirtyOffsetX: 7
    readonly property int dirtyLastX: 3

    // ============================
    // State
    // ============================
    property int createdCount: 0
    property int pooledCount: 0
    property int reusedCount: 0

    // ============================
    // Helpers
    // ============================
    ListModel {
        id: cards
    }

    Component {
        id: cardDelegate

        WallpaperCard {
            property bool reusedOnce: false

            Component.onCompleted: suite.createdCount += 1
            GridView.onPooled: suite.pooledCount += 1
            GridView.onReused: {
                suite.reusedCount += 1
                reusedOnce = true
            }
        }
    }

    Component {
        id: listDelegate

        WallpaperCardList {
            property bool reusedOnce: false

            tags: []
            ListView.onPooled: suite.pooledCount += 1
            ListView.onReused: {
                suite.reusedCount += 1
                reusedOnce = true
            }
        }
    }

    function populate() {
        cards.clear()
        for (let i = 0; i < suite.itemCount; ++i) {
            cards.append({
                folderId: "folder-" + i,
                title: "Item " + i,
                preview: "",
                approved: false,
                isWorkshop: false,
                type: "Scene",
                previewIsThumb: false,
                poster: "",
                strip: "",
                stripFrameWidth: 0,
                stripFrameHeight: 0,
                stripFrameCount: 0,
                stripFrameDurationMs: 0,
                stripLoopCount: 0
            })
        }
    }

    function resetCounts() {
        suite.createdCount = 0
        suite.pooledCount = 0
        suite.reusedCount = 0
    }

    function maxScrollY(view) {
        return Math.max(0, view.originY + view.contentHeight + view.bottomMargin - view.height)
    }

    function scrollTo(view, y) {
        view.contentY = Math.min(Math.max(0, y), suite.maxScrollY(view))
        wait(0)
    }

    function scrollDownAndUp(view, steps, step) {
        for (let i = 1; i < steps; ++i)
            suite.scrollTo(view, i * step)
        for (let i = steps - 1; i >= 0; --i)
            suite.scrollTo(view, i * step)
    }

    function liveCards(flickable) {
        const found = []
        const items = flickable.contentItem.children
        for (let i = 0; i < items.length; ++i) {
            if (items[i].folderId !== undefined)
                found.push(items[i])
        }
        return found
    }

    // Leaves state a reused delegate must clear: reveal, warp shift and last position.
    function dirtyGridCards(view) {
        for (const card of suite.liveCards(view)) {
            card.reusedOnce = false
            card.revealed = true
            card._lastX = suite.dirtyLastX
            card.transform[0].x = suite.dirtyOffsetX
        }
    }

    function dirtyListCards(view) {
        for (const card of suite.liveCards(view)) {
            card.reusedOnce = false
            card.revealed = true
        }
    }

    function verifyGridReset(card) {
        verify(!card.revealed, "reused card " + card.folderId + " should hide its reveal")
        compare(card.transform[0].x, 0, card.folderId + " warp shift x")
        compare(card.transform[0].y, 0, card.folderId + " warp shift y")
        verify(isNaN(card._lastX) || card._lastX === card.x, card.folderId + " last x should reset")
    }

    function verifyListReset(card) {
        verify(!card.revealed, "reused card " + card.folderId + " should hide its reveal")
    }

    function cellBudget() {
        const visibleRows = Math.ceil(suite.gridHeight / grid.cellHeight)
        const bufferRows = Math.ceil(grid.grid.cacheBuffer / grid.cellHeight)
        return (visibleRows + 2 * bufferRows) * grid.columns
    }

    // ============================
    // Main logic
    // ============================
    Item {
        id: stage

        anchors.fill: parent
    }

    VirtualGrid {
        id: grid

        parent: stage
        width: suite.gridWidth
        height: suite.gridHeight
        itemWidth: suite.itemSize
        itemHeight: suite.itemSize
        gap: suite.gap
        padding: suite.padding
        model: cards
        delegate: cardDelegate
    }

    function test_scroll_down_and_up_reuses_cards() {
        suite.populate()
        waitForRendering(grid)
        const view = grid.grid
        const rows = Math.ceil(suite.itemCount / grid.columns)
        const budget = suite.cellBudget()
        suite.resetCounts()

        suite.scrollDownAndUp(view, rows, grid.cellHeight)

        console.log("GridReuse created=" + suite.createdCount + " pooled=" + suite.pooledCount
                    + " reused=" + suite.reusedCount + " budget=" + budget + " rows=" + rows)
        verify(suite.createdCount <= budget,
               "created " + suite.createdCount + " WallpaperCard delegates during scroll, budget " + budget)
        verify(suite.reusedCount > 0, "no delegate was reused during scroll")
    }

    function test_grid_reuse_resets_card_state() {
        suite.populate()
        waitForRendering(grid)
        const view = grid.grid
        const rows = Math.ceil(suite.itemCount / grid.columns)
        suite.dirtyGridCards(view)
        suite.resetCounts()

        suite.scrollDownAndUp(view, rows, grid.cellHeight)

        const reused = suite.liveCards(view).filter(card => card.reusedOnce)
        verify(reused.length > 0, "no live card was reused during scroll")
        for (const card of reused)
            suite.verifyGridReset(card)
    }

    function test_list_reuse_resets_card_state() {
        suite.populate()
        const list = Qt.createQmlObject('import LwpeGui.Controls; VirtualList { }', stage, "listReuse")
        list.width = suite.gridWidth
        list.height = suite.gridHeight
        list.itemHeight = suite.listItemHeight
        list.gap = suite.gap
        list.padding = suite.padding
        list.model = cards
        list.delegate = listDelegate
        waitForRendering(list)
        const view = list.list
        suite.dirtyListCards(view)
        suite.resetCounts()

        suite.scrollDownAndUp(view, suite.itemCount, list.cellHeight)

        const reused = suite.liveCards(view).filter(card => card.reusedOnce)
        verify(reused.length > 0, "no live list card was reused during scroll")
        for (const card of reused)
            suite.verifyListReset(card)
        list.destroy()
    }
}
