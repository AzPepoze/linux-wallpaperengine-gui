import QtQuick
import QtTest
import LwpeGui.Controls
import LwpeGui.Features.Wallpaper
import LwpeGui.Features.Workshop
import LwpeGui.Models
import LwpeGui.Theme

TestCase {
    id: suite

    name: "Workshop"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    // ============================
    // Config
    // ============================
    readonly property int pageItems: 50
    readonly property int totalItems: 120
    readonly property int searchMaxWidth: 300

    // ============================
    // State
    // ============================
    property var created: []

    QtObject {
        id: i18n

        property int revision: 0

        function t(key, params) {
            return params && params.count !== undefined ? key + ":" + params.count : key
        }
    }

    Component {
        id: steamComponent

        MockSteam {}
    }

    Component {
        id: modelComponent

        WorkshopModel {}
    }

    Component {
        id: filtersComponent

        QtObject {
            property var filters: ({})
            property var defaults: ({})

            signal loaded()

            function load() {
                loaded()
            }

            function toggleTag(key, item) {
                void key
                void item
                filters = Object.assign({}, filters)
            }

            function setTags(key, items, state) {
                void key
                void items
                void state
                filters = Object.assign({}, filters)
            }

            function reset() {
                filters = ({})
            }
        }
    }

    Component {
        id: screensComponent

        QtObject {
            property int count: 1
            property bool cloneMode: false
            property bool spanMode: false
            property string selectedScreen: ""

            function apply(fileId) {
                void fileId
            }
        }
    }

    Component {
        id: viewComponent

        WorkshopView {}
    }

    Component {
        id: settingsComponent

        QtObject {
            property bool enableGridWarpAnimation: true
            property bool dynamicSidebarTheme: false

            function value(key) {
                void key
                return false
            }
        }
    }

    Component {
        id: wallpaperCardComponent

        WallpaperCard {}
    }

    // ============================
    // Helpers
    // ============================
    function track(object) {
        suite.created.push(object)
        return object
    }

    function pagedItems(page) {
        const items = []
        const first = (page - 1) * suite.pageItems
        const last = Math.min(suite.totalItems, first + suite.pageItems)
        for (let id = first + 1; id <= last; id += 1)
            items.push({ publishedfileid: String(id), result: 1, title: "Item " + id, tags: ["Anime"], subscriptions: 1, views: 2 })
        return items
    }

    function pagedAnswer(args) {
        return { result: { items: suite.pagedItems(args[0].page), total: suite.totalItems }, error: "" }
    }

    function build(synchronous, overrides, workshopFilters, screens, settings) {
        const steam = suite.track(steamComponent.createObject(suite, { synchronous: synchronous }))
        steam.answers = Object.assign({}, steam.answers, { query: suite.pagedAnswer }, overrides || {})
        const model = suite.track(modelComponent.createObject(suite))
        verify(model !== null, modelComponent.errorString())
        const view = suite.track(viewComponent.createObject(suite, {
            steam: steam,
            model: model,
            i18n: i18n,
            workshopFilters: workshopFilters || null,
            screens: screens || null,
            settings: settings || null,
            width: 1200,
            height: 800
        }))
        return { steam: steam, model: model, view: view, controller: view.controller, store: view.store }
    }

    function findDeep(item, check) {
        if (item === null || item === undefined)
            return null
        if (check(item))
            return item
        const children = item.children || []
        for (let i = 0; i < children.length; i += 1) {
            const found = suite.findDeep(children[i], check)
            if (found !== null)
                return found
        }
        return null
    }

    function buttonWithText(rootItem, text) {
        return suite.findDeep(rootItem, item => item.clicked !== undefined && suite.findDeep(item, child => child !== item && child.text === text) !== null)
    }

    function cardFor(rootItem, folderId) {
        return suite.findDeep(rootItem, item => item.folderId === folderId)
    }

    function effectiveOpacity(item) {
        let opacity = 1
        let current = item
        while (current) {
            opacity *= current.opacity
            current = current.parent
        }
        return opacity
    }

    function effectiveScale(item) {
        let scale = 1
        let current = item
        while (current) {
            scale *= current.scale
            current = current.parent
        }
        return scale
    }

    function transitionGrid(rootItem) {
        return suite.findDeep(rootItem, item => item.visible === true && item.transitionEnabled !== undefined && item.awaitingData !== undefined)
    }

    function transitionSpinnerVisible(rootItem) {
        const spinner = suite.findDeep(rootItem, item => item.objectName === "transitionSpinner" && item.visible === true)
        return spinner !== null && suite.effectiveOpacity(spinner) > 0
    }

    function fullWorkshopItem() {
        return {
            publishedfileid: "1",
            result: 1,
            title: "Sidebar Title",
            description: "Sidebar description text",
            tags: ["SidebarTagOne", "SidebarTagTwo"],
            preview_url: "",
            subscriptions: 5,
            views: 7,
            favorites: 1234,
            creator: "987654321",
            file_size: 1234567,
            fileSize: 1234567,
            numUpvotes: 42,
            time_created: 1700000000,
            time_updated: 1710000000
        }
    }

    function inSidebar(item) {
        let parent = item.parent
        while (parent) {
            if (parent.contentKey !== undefined)
                return true
            parent = parent.parent
        }
        return false
    }

    function sidebarTextMatch(rootItem, text) {
        return suite.findDeep(rootItem, item => typeof item.text === "string" && item.text.indexOf(text) >= 0 && suite.inSidebar(item))
    }

    function lastQuery(steam) {
        const queries = steam.callsFor("query")
        return queries[queries.length - 1].args[0]
    }

    function cleanup() {
        suite.created.forEach(object => object.destroy())
        suite.created = []
    }

    // ============================
    // Tests: search and paging
    // ============================
    function test_search_sends_filter_and_paging_params() {
        const built = build(true)
        const params = suite.lastQuery(built.steam)

        compare(params.search_text, "")
        compare(params.page, 1)
        compare(params.query_type, 0)
        compare(params.item_type, 13)
        compare(params.numperpage, 50)
        verify(!("requiredtags" in params))
        verify(!("excludedtags" in params))

        built.controller.searchText = "forest"
        built.controller.sortOrder = "1"
        built.controller.itemType = "0"
        built.controller.pageSize = "100"
        built.controller.search()
        const next = suite.lastQuery(built.steam)
        compare(next.search_text, "forest")
        compare(next.query_type, 1)
        compare(next.item_type, 0)
        compare(next.numperpage, 100)

        built.controller.infiniteScroll = true
        built.controller.search()
        compare(suite.lastQuery(built.steam).numperpage, 50)
        suite.cleanup()
    }

    function test_tags_are_sent_to_steam_query() {
        const built = build(true)
        built.controller.requiredTags = ["Anime"]
        built.controller.excludedTags = ["Mature"]
        built.controller.search()
        const params = suite.lastQuery(built.steam)
        compare(params.requiredtags.length, 1)
        compare(params.requiredtags[0], "Anime")
        compare(params.excludedtags.length, 1)
        compare(params.excludedtags[0], "Mature")
        suite.cleanup()
    }

    function test_pagination_replaces_pages_and_appends_when_infinite() {
        const built = build(true)
        compare(built.model.count, suite.pageItems)
        compare(built.model.page, 1)
        verify(built.controller.hasMore)

        built.controller.changePage(1)
        compare(built.controller.currentPage, 1)
        compare(built.model.page, 2)
        compare(built.model.count, suite.pageItems)

        built.controller.changePage(2)
        verify(!built.controller.hasMore)
        compare(built.model.count, 20)

        built.controller.infiniteScroll = true
        built.controller.search()
        built.controller.changePage(1)
        compare(built.model.count, 2 * suite.pageItems)
        compare(built.model.page, 2)
        suite.cleanup()
    }

    function test_empty_result_shows_inline_state_without_toast() {
        const built = build(true, { query: args => ({ result: { items: [], total: 0 }, error: "" }) })
        const before = ToastManager.model.count
        built.controller.changePage(4)
        compare(built.model.count, 0)
        tryVerify(() => suite.findDeep(built.view, item => item.title === "playlist.messages.noItemsFound" && item.visible === true) !== null)
        compare(ToastManager.model.count, before)
        suite.cleanup()
    }

    function test_page_error_shows_error_browsing_toast() {
        let calls = 0
        const built = build(true, { query: args => {
            calls += 1
            return calls === 1 ? suite.pagedAnswer([args]) : { result: undefined, error: "page failed" }
        } })
        built.controller.changePage(1)
        compare(built.controller.searchError, "page failed")
        compare(ToastManager.model.get(0).message, "playlist.messages.errorBrowsing")
        suite.cleanup()
    }

    function test_failed_page_shows_error_with_retry_and_pagination() {
        let calls = 0
        const built = build(true, { query: args => {
            calls += 1
            return calls === 1 ? suite.pagedAnswer([args]) : { result: undefined, error: "Steam query failed with result 3" }
        } })
        built.controller.changePage(1)
        compare(built.controller.searchError, "Steam query failed with result 3")
        compare(built.model.count, 0)
        tryVerify(() => suite.findDeep(built.view, item => item.title === "Steam query failed with result 3" && item.visible === true) !== null)
        verify(suite.findDeep(built.view, item => item.title === "playlist.messages.noItemsFound" && item.visible === true) === null)
        const retry = suite.buttonWithText(built.view, "Retry")
        verify(retry !== null && retry.visible, "retry button visible on error page")
        verify(built.view.browse.showPagination, "pagination stays visible on error page > 1")
        verify(suite.findDeep(built.view, item => item.text === "Prev") !== null)
        suite.cleanup()
    }

    function test_empty_page_with_total_keeps_pagination_visible() {
        const built = build(true, { query: args => args.page === 1 ? suite.pagedAnswer([args]) : { result: { items: [], total: suite.totalItems }, error: "" } })
        built.controller.changePage(1)
        compare(built.model.count, 0)
        verify(built.model.totalItems === suite.totalItems)
        verify(built.view.browse.showPagination, "pagination stays visible on empty page with total > 0")
        tryVerify(() => suite.findDeep(built.view, item => item.title === "playlist.messages.noItemsFound" && item.visible === true) !== null)
        suite.cleanup()
    }

    function test_change_page_while_loading_sends_one_query() {
        const built = build(false)
        built.steam.flush()
        verify(built.controller.browseLoading)
        const before = built.steam.callsFor("query").length
        built.controller.changePage(1)
        built.controller.changePage(1)
        compare(built.steam.callsFor("query").length, before)
        built.steam.flush()
        verify(!built.controller.browseLoading)
        built.controller.changePage(1)
        compare(built.steam.callsFor("query").length, before + 1)
        built.steam.flush()
        compare(built.model.page, 2)
        suite.cleanup()
    }




    function test_async_answers_arrive_after_flush() {
        const built = build(false)
        built.steam.flush()
        compare(built.controller.browseLoading, true)
        compare(built.model.count, 0)

        built.steam.flush()
        compare(built.controller.browseLoading, false)
        compare(built.model.count, suite.pageItems)
        suite.cleanup()
    }

    function test_page_change_plays_exit_before_replacing_cards() {
        const built = suite.build(false)
        built.steam.flush()
        built.steam.flush()
        compare(built.model.page, 1)
        tryVerify(() => suite.cardFor(built.view, "1") !== null)
        waitForRendering(built.view)
        tryVerify(() => suite.effectiveOpacity(suite.cardFor(built.view, "1")) > 0.99, 5000)

        const next = suite.buttonWithText(built.view, "Next")
        verify(next !== null, "Next button exists")
        mouseClick(next)

        let intermediateFrames = 0
        let enterIntermediateFrames = 0
        let enterStaggeredFrames = 0
        let enterScaleFrames = 0
        let replacementsBeforeExitEnd = 0
        let emptyWithoutSpinner = 0
        let sawNewCard = false
        const start = Date.now()
        while (Date.now() - start < 8000) {
            const oldCard = suite.cardFor(built.view, "1")
            const newCard = suite.cardFor(built.view, "51")
            const oldOpacity = oldCard ? suite.effectiveOpacity(oldCard) : 0
            if (newCard !== null)
                sawNewCard = true
            if (oldCard && oldOpacity > 0 && oldOpacity < 1)
                intermediateFrames += 1
            if (newCard !== null && oldCard && oldOpacity > 0)
                replacementsBeforeExitEnd += 1
            const anyCard = oldCard !== null || newCard !== null
            const spinVis = suite.transitionSpinnerVisible(built.view)
            const grid = suite.transitionGrid(built.view)
            if (!anyCard && !spinVis)
                emptyWithoutSpinner += 1
            if (grid && grid.awaitingData && !spinVis)
                emptyWithoutSpinner += 1
            const newOpacities = []
            let anyEnterIntermediate = false
            let anyEnterScale = false
            for (const newId of ["51", "52", "53"]) {
                const enterCard = suite.cardFor(built.view, newId)
                if (enterCard === null)
                    continue
                const enterOpacity = suite.effectiveOpacity(enterCard)
                newOpacities.push(enterOpacity)
                if (enterOpacity > 0 && enterOpacity < 1)
                    anyEnterIntermediate = true
                const enterScale = suite.effectiveScale(enterCard)
                if (enterScale > 0 && enterScale < 1)
                    anyEnterScale = true
            }
            if (anyEnterIntermediate)
                enterIntermediateFrames += 1
            if (anyEnterScale)
                enterScaleFrames += 1
            if (newOpacities.length >= 2 && Math.max(...newOpacities) - Math.min(...newOpacities) > 0.01)
                enterStaggeredFrames += 1
            if (sawNewCard && newCard && suite.effectiveOpacity(newCard) > 0.99)
                break
            wait(16)
            if (grid && grid.awaitingData)
                built.steam.flush()
        }

        console.log("PageExit intermediate=" + intermediateFrames + " enterIntermediate=" + enterIntermediateFrames + " enterStaggered=" + enterStaggeredFrames + " enterScale=" + enterScaleFrames + " earlyReplace=" + replacementsBeforeExitEnd + " emptyNoSpinner=" + emptyWithoutSpinner)
        verify(intermediateFrames >= 3, "old cards need >= 3 intermediate-opacity frames, got " + intermediateFrames)
        verify(enterIntermediateFrames >= 3, "new cards need >= 3 intermediate-opacity frames, got " + enterIntermediateFrames)
        verify(enterStaggeredFrames >= 1, "new cards need a staggered enter frame, got " + enterStaggeredFrames)
        verify(enterScaleFrames >= 3, "new cards need >= 3 intermediate-scale frames, got " + enterScaleFrames)
        compare(replacementsBeforeExitEnd, 0, "new cards appeared before old opacity reached 0")
        compare(emptyWithoutSpinner, 0, "grid was empty without the spinner on some frame")
        verify(sawNewCard, "new page card never appeared")
        tryVerify(() => suite.effectiveOpacity(suite.cardFor(built.view, "51")) > 0.99, 5000)
        compare(built.model.page, 2)
        suite.cleanup()
    }

    function test_results_enter_starts_from_animation_from_values() {
        const built = suite.build(true)
        const results = suite.findDeep(built.view, item => item.objectName === "results")
        verify(results !== null)

        built.model.clear()
        verify(!results.visible)
        built.controller.search()
        verify(results.visible)
        compare(results.opacity, 0)
        compare(results.y, built.view.browse.resultsOffsetY)
        tryVerify(() => results.opacity === 1)
        compare(results.y, 0)
        suite.cleanup()
    }

    // ============================
    // Tests: Steam availability
    // ============================
    function test_fallback_is_visible_when_steam_is_unavailable() {
        const built = build(true, { isRunning: () => ({ result: false, error: "" }) })
        compare(built.controller.steamRunning, false)
        compare(built.view.fallback.visible, true)
        compare(built.view.browse.visible, false)
        compare(built.view.fallback.noticeMessage, "")
        compare(built.steam.callsFor("query").length, 0)
        suite.cleanup()
    }

    function test_steam_offline_error_shows_fallback_and_toast() {
        const message = "Steamworks client not initialized"
        const built = build(true, { query: () => ({ result: undefined, error: message }) })
        const before = ToastManager.model.count
        built.controller.search()
        compare(built.controller.steamRunning, false)
        compare(built.controller.searchError, message)
        compare(built.view.fallback.visible, true)
        compare(built.view.fallback.noticeMessage, message)
        verify(ToastManager.model.count > before)
        suite.cleanup()
    }

    function test_fallback_follows_availability_changes() {
        const built = build(true)
        compare(built.view.browse.visible, true)
        built.steam.available = false
        compare(built.controller.steamRunning, false)
        compare(built.view.fallback.visible, true)
        suite.cleanup()
    }

    // ============================
    // Tests: downloads
    // ============================
    function test_polling_runs_only_while_a_download_is_active() {
        const built = build(true)
        compare(built.store.pollTimer.running, false)

        built.store.subscribe("1")
        compare(built.store.pollTimer.running, true)

        built.steam.answers = Object.assign({}, built.steam.answers, {
            subscribedItems: () => ({ result: ["1"], error: "" }),
            downloadingItems: () => ({ result: [{ fileId: "1", current: "512", total: "1024", state: 16 }], error: "" })
        })
        built.store.poll()
        compare(built.store.progress["1"].current, 512)
        compare(built.store.progress["1"].total, 1024)
        compare(built.store.stateFor("1").percent, 50)
        compare(built.store.stateFor("1").isDownloading, true)

        built.steam.answers = Object.assign({}, built.steam.answers, {
            downloadingItems: () => ({ result: [], error: "" }),
            installInfo: args => ({ result: args[0] === "1" ? { folder: "1" } : null, error: "" })
        })
        built.store.poll()
        compare(built.store.progress["1"], undefined)
        compare(built.store.stateFor("1").isDownloaded, true)
        compare(built.store.pollTimer.running, false)
        suite.cleanup()
    }

    function test_installed_subscription_is_marked_downloaded() {
        const built = build(true, {
            subscribedItems: () => ({ result: ["5"], error: "" }),
            installInfo: args => ({ result: args[0] === "5" ? { folder: "5" } : null, error: "" })
        })
        built.store.poll()
        compare(built.store.stateFor("5").isDownloaded, true)
        compare(built.store.stateFor("5").isDownloading, false)
        compare(built.store.pollTimer.running, false)
        suite.cleanup()
    }

    function test_queued_download_is_dropped_after_missing_ticks() {
        const built = build(true, {
            subscribedItems: () => ({ result: [], error: "" })
        })
        built.store.subscribe("2")
        for (let tick = 1; tick < built.store.maxMissingTicks; tick += 1)
            built.store.poll()
        verify(built.store.progress["2"] !== undefined)

        built.store.poll()
        compare(built.store.progress["2"], undefined)
        compare(built.store.pollTimer.running, false)
        suite.cleanup()
    }

    function test_stopped_steam_clears_download_progress() {
        const built = build(true)
        built.store.subscribe("3")
        compare(built.store.pollTimer.running, true)

        built.steam.answers = Object.assign({}, built.steam.answers, {
            isRunning: () => ({ result: false, error: "" })
        })
        built.store.poll()
        compare(Object.keys(built.store.progress).length, 0)
        compare(built.store.pollTimer.running, false)
        suite.cleanup()
    }

    function test_subscribe_failure_rolls_back_progress() {
        const built = build(true, {
            subscribe: () => ({ result: undefined, error: "Steamworks client not initialized" })
        })
        built.store.subscribe("4")
        compare(built.store.progress["4"], undefined)
        compare(built.store.stateFor("4").isSubscribed, false)
        suite.cleanup()
    }

    // ============================
    // Tests: filter panel and sidebar
    // ============================
    function test_filter_button_toggles_panel_and_change_researches() {
        const filters = suite.track(filtersComponent.createObject(suite))
        verify(filters !== null, filtersComponent.errorString())
        const built = suite.build(true, {}, filters)
        compare(built.controller.showFilterPanel, false)
        verify(built.view.filterPanel.item !== null)
        compare(built.view.filterPanel.item.width, 0)

        const filterButton = suite.buttonWithText(built.view, "workshop.controls.filter")
        verify(filterButton !== null)
        mouseClick(filterButton)
        compare(built.controller.showFilterPanel, true)
        tryVerify(() => built.view.filterPanel.item.width > 0)

        const queries = built.steam.callsFor("query").length
        filters.toggleTag("tags", "Anime")
        compare(built.steam.callsFor("query").length, queries + 1)

        mouseClick(filterButton)
        compare(built.controller.showFilterPanel, false)
        suite.cleanup()
    }

    function test_filter_panel_hides_source_category_only() {
        const filters = suite.track(filtersComponent.createObject(suite))
        const built = suite.build(true, {}, filters)
        verify(built.view.filterPanel.item !== null)
        verify(suite.findDeep(built.view.filterPanel.item, item => item.objectName === "filterCategory-tags") !== null)
        verify(suite.findDeep(built.view.filterPanel.item, item => item.objectName === "filterCategory-sourcetags") === null)
        suite.cleanup()
    }

    function test_search_input_grows_to_max_width_and_shrinks() {
        const built = suite.build(true)
        const search = suite.findDeep(built.view, item => item.placeholderText === "workshop.controls.searchPlaceholder")
        verify(search !== null)

        built.view.width = 3000
        tryVerify(() => search.width === suite.searchMaxWidth)

        built.view.width = 600
        tryVerify(() => search.width < suite.searchMaxWidth)
        verify(search.width > 0)
        suite.cleanup()
    }

    function test_card_click_selects_item_and_search_closes_sidebar() {
        const built = suite.build(true)
        tryVerify(() => suite.cardFor(built.view, "1") !== null)
        waitForRendering(built.view)
        mouseClick(suite.cardFor(built.view, "1"))
        compare(built.view.browse.selectedItemId, "1")
        verify(built.view.browse.selectedWallpaper !== null)

        built.controller.search()
        compare(built.view.browse.selectedItemId, "")
        verify(built.view.browse.selectedWallpaper === null)
        suite.cleanup()
    }

    function test_sidebar_shows_full_workshop_item_fields() {
        const item = suite.fullWorkshopItem()
        const built = suite.build(true, { query: () => ({ result: { items: [item], total: 1 }, error: "" }) })
        tryVerify(() => suite.cardFor(built.view, "1") !== null)
        waitForRendering(built.view)
        mouseClick(suite.cardFor(built.view, "1"))

        tryVerify(() => suite.sidebarTextMatch(built.view, item.title) !== null)
        verify(suite.sidebarTextMatch(built.view, item.description) !== null, "sidebar description")
        verify(suite.sidebarTextMatch(built.view, item.tags[0]) !== null, "sidebar first tag")
        verify(suite.sidebarTextMatch(built.view, item.tags[1]) !== null, "sidebar second tag")
        verify(suite.sidebarTextMatch(built.view, "sidebar.workshop.created:") !== null, "sidebar created date row")
        verify(suite.sidebarTextMatch(built.view, "sidebar.workshop.updated:") !== null, "sidebar updated date row")
        verify(suite.sidebarTextMatch(built.view, Qt.locale().toString(item.favorites, "f", 0)) !== null, "sidebar favorites value")
        verify(suite.sidebarTextMatch(built.view, "by " + item.creator) !== null, "sidebar creator")
        verify(suite.sidebarTextMatch(built.view, "1.18 MB") !== null, "sidebar file size")
        verify(suite.sidebarTextMatch(built.view, Qt.locale().toString(42, "f", 0)) !== null, "sidebar upvotes")
        suite.cleanup()
    }

    function test_sidebar_content_visible_and_apply_matches_download_state() {
        const item = suite.fullWorkshopItem()
        const screens = suite.track(screensComponent.createObject(suite))
        verify(screens !== null, screensComponent.errorString())
        const built = suite.build(true, { query: () => ({ result: { items: [item], total: 1 }, error: "" }) }, null, screens)
        tryVerify(() => suite.cardFor(built.view, "1") !== null)
        waitForRendering(built.view)
        mouseClick(suite.cardFor(built.view, "1"))

        tryVerify(() => suite.sidebarTextMatch(built.view, item.title) !== null)
        verify(suite.sidebarTextMatch(built.view, "by " + item.creator) !== null, "sidebar creator")
        verify(suite.sidebarTextMatch(built.view, item.tags[0]) !== null, "sidebar tag")
        verify(suite.sidebarTextMatch(built.view, "sidebar.workshop.fileSize:") !== null, "sidebar file size row")
        verify(suite.sidebarTextMatch(built.view, "1.18 MB") !== null, "sidebar file size")

        const content = suite.findDeep(built.view, entry => entry.projectData !== undefined && entry.creator !== undefined)
        verify(content !== null, "workshop sidebar content exists")
        verify(content.height > 0, "workshop sidebar content has height")
        verify(content.parent.height > 0, "sidebar content loader has height")
        const actions = suite.findDeep(built.view, entry => entry.canSubscribe !== undefined && entry.wallpaperId !== undefined)
        verify(actions !== null && actions.height > 0, "workshop actions have height")

        const apply = suite.buttonWithText(built.view, "sidebar.apply")
        verify(apply !== null, "apply button exists")
        compare(apply.enabled, false)
        const reason = suite.findDeep(built.view, entry => entry.objectName === "applyReason")
        verify(reason !== null && reason.visible, "apply reason visible when not downloaded")
        compare(reason.text, "sidebar.workshop.downloadToApply")

        built.steam.answers = Object.assign({}, built.steam.answers, {
            subscribedItems: () => ({ result: ["1"], error: "" }),
            installInfo: args => ({ result: args[0] === "1" ? { folder: "1" } : null, error: "" })
        })
        built.store.poll()
        compare(built.store.stateFor("1").isDownloaded, true)
        tryVerify(() => apply.enabled === true)
        verify(!reason.visible, "apply reason hidden once downloaded")
        suite.cleanup()
    }

    function test_item_count_uses_locale_grouping() {
        const total = 1981680
        const expected = Qt.locale().toString(total, "f", 0)
        verify(expected.indexOf("e+") < 0, "locale count is exponential: " + expected)
        const built = suite.build(true, { query: () => ({ result: { items: [], total: total }, error: "" }) })
        const text = "workshop.controls.itemsFound:" + expected
        tryVerify(() => suite.findDeep(built.view, item => item.text === text) !== null)
        suite.cleanup()
    }

    // ============================
    // Tests: toolbar row alignment
    // ============================
    function test_workshop_row_controls_share_vertical_center() {
        const built = suite.build(true, null)
        wait(20)
        const controls = suite.findDeep(built.view, item => item.rowHeight !== undefined && item.toggleGap !== undefined)
        verify(controls !== null, "WorkshopControls must exist")
        const infinite = suite.findDeep(controls, item => item.trackHeight !== undefined)
        const viewToggle = suite.findDeep(controls, item => item.activeItem !== undefined)
        const sidebar = suite.findDeep(controls, item => item.buttonSize !== undefined)
        verify(infinite !== null && viewToggle !== null && sidebar !== null)

        const geos = {
            infiniteSwitch: suite.vCenterGeometry(infinite, controls),
            viewToggle: suite.vCenterGeometry(viewToggle, controls),
            sidebarToggle: suite.vCenterGeometry(sidebar, controls),
            pill: suite.vCenterGeometry(viewToggle.activeItem, controls)
        }

        compare(viewToggle.height, Theme.toolbarControlHeight, "ViewToggle height")
        compare(sidebar.height, Theme.toolbarControlHeight, "SidebarToggle height")
        verify(Math.abs(geos.viewToggle.center - geos.sidebarToggle.center) <= 1, "ViewToggle and SidebarToggle centers differ")
        verify(Math.abs(geos.infiniteSwitch.center - geos.viewToggle.center) <= 1, "Infinite switch and ViewToggle centers differ")
        verify(Math.abs(geos.pill.center - geos.viewToggle.center) <= 1, "selected pill not centered in capsule")
        suite.cleanup()
    }

    // ============================
    // Tests: remote previews, warp and toolbar layout
    // ============================
    function makeCard(preview) {
        const card = suite.track(wallpaperCardComponent.createObject(suite, {
            index: 0,
            folderId: "remote-card",
            title: "Remote Card",
            preview: preview,
            approved: false,
            isWorkshop: true,
            previewIsThumb: false,
            poster: "",
            strip: "",
            stripFrameWidth: 0,
            stripFrameHeight: 0,
            stripFrameCount: 0,
            stripFrameDurationMs: 0,
            stripLoopCount: 0,
            width: 170,
            height: 170
        }))
        verify(card !== null, wallpaperCardComponent.errorString())
        return card
    }

    function test_workshop_card_http_gif_advances_frames() {
        const card = suite.makeCard(workshopGifHttpUrl)
        const preview = suite.findDeep(card, item => item.useGif !== undefined)
        verify(preview !== null, "AnimatedPreviewImage exists on workshop card")
        tryVerify(() => preview.playing === true, 5000)
        compare(preview.frameCount, 3)
        const seen = {}
        const start = Date.now()
        while (Date.now() - start < 1000) {
            wait(50)
            if (preview.playing)
                seen[preview.currentFrame] = true
        }
        verify(Object.keys(seen).length >= 3, "distinct frames in 1s: " + Object.keys(seen).join(","))
        suite.cleanup()
    }

    function test_workshop_card_http_static_image_ready() {
        const card = suite.makeCard(workshopStaticHttpUrl)
        const preview = suite.findDeep(card, item => item.useGif !== undefined)
        verify(preview !== null, "AnimatedPreviewImage exists on workshop card")
        tryVerify(() => preview.status === Image.Ready, 5000)
        suite.cleanup()
    }

    function test_workshop_grid_warp_enabled_when_setting_on() {
        const settings = suite.track(settingsComponent.createObject(suite))
        verify(settings !== null, settingsComponent.errorString())
        const built = suite.build(true, null, null, null, settings)
        const grid = suite.findDeep(built.view, item => item.warpEnabled !== undefined && item.grid !== undefined)
        verify(grid !== null, "Workshop VirtualGrid exists")
        verify(grid.warpEnabled, "warpEnabled with setting on")
        verify(grid.grid.warpActive, "GridView warpActive with setting on")
        suite.cleanup()
    }

    function toolbarRect(item, toolbar) {
        const origin = item.mapToItem(toolbar, 0, 0)
        return { x: origin.x, y: origin.y, width: item.width, height: item.height }
    }

    function checkToolbarNoOverlap(toolbar, label) {
        const kids = []
        for (let i = 0; i < toolbar.children.length; i += 1) {
            const child = toolbar.children[i]
            if (child.x !== undefined && child.visible && child.width > 0 && child.height > 0)
                kids.push(child)
        }
        verify(kids.length > 0, label + ": toolbar children exist")
        for (let i = 0; i < kids.length; i += 1) {
            const a = suite.toolbarRect(kids[i], toolbar)
            for (let j = i + 1; j < kids.length; j += 1) {
                const b = suite.toolbarRect(kids[j], toolbar)
                const overlapX = Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x)
                const overlapY = Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y)
                verify(!(overlapX > 1 && overlapY > 1), label + ": children " + i + " and " + j + " intersect (" + overlapX + "x" + overlapY + ")")
            }
        }
    }

    function test_toolbar_children_do_not_intersect() {
        const built = suite.build(true, { query: () => ({ result: { items: suite.pagedItems(1), total: 1982065 }, error: "" }) })
        const controls = suite.findDeep(built.view, item => item.rowHeight !== undefined && item.toggleGap !== undefined)
        verify(controls !== null, "WorkshopControls exists")
        const toolbar = suite.findDeep(controls, item => item.flexibleItem !== undefined && item.groups !== undefined)
        verify(toolbar !== null, "toolbar WrapRow exists")
        tryVerify(() => suite.findDeep(controls, item => typeof item.text === "string" && item.text.indexOf("itemsFound") >= 0 && item.visible) !== null)
        wait(80)
        suite.checkToolbarNoOverlap(toolbar, "wide")
        built.view.width = 600
        wait(120)
        suite.checkToolbarNoOverlap(toolbar, "narrow")
        built.view.width = 400
        wait(120)
        suite.checkToolbarNoOverlap(toolbar, "very narrow")
        suite.cleanup()
    }

    function vCenterGeometry(item, container) {
        const top = item.mapToItem(container, 0, 0).y
        return { top: top, height: item.height, center: top + item.height / 2 }
    }
}
