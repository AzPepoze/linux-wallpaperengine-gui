import QtQuick
import QtTest
import LwpeGui.Features.Home
import LwpeGui.Features.Wallpaper
import LwpeGui.Layout
import LwpeGui.Theme

TestCase {
    id: suite

    name: "Home"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    Item {
        id: stage

        anchors.fill: parent
    }

    function make(qml) {
        return Qt.createQmlObject("import QtQuick; import LwpeGui.Controls; import LwpeGui.Features.Home; import LwpeGui.Features.Wallpaper; " + qml, stage, "dyn")
    }

    function test_wallpaper_cards_instantiate() {
        const grid = suite.make('WallpaperCard { index: 0; folderId: "x"; title: "Alpha"; preview: ""; approved: false; isWorkshop: false; previewIsThumb: false; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 }')
        verify(grid !== null)
        grid.destroy()
        const list = suite.make('WallpaperCardList { index: 0; folderId: "x"; title: "Alpha"; preview: ""; approved: false; isWorkshop: true; tags: []; type: ""; previewIsThumb: false; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 }')
        verify(list !== null)
        list.destroy()
    }

    function test_small_components_instantiate() {
        for (const qml of [
            'DownloadedBadge { size: 14 }',
            'StatusState { severity: "error"; icon: "warning"; title: "Steam Workshop path not found"; actionText: "Configure" }',
            'StatusState { severity: "warn"; title: "Wallpaper Engine Assets not found" }',
            'StatItem { iconName: "visibility"; label: "1" }'
        ]) {
            const item = suite.make(qml)
            verify(item !== null, qml)
            item.destroy()
        }
    }

    function test_toolbar_and_search_instantiate() {
        const toolbar = suite.make('WallpaperToolbar { i18n: ctxI18n }')
        verify(toolbar !== null)
        toolbar.destroy()
        const search = suite.make('StatusSearch { i18n: ctxI18n; activeTitle: "Alpha" }')
        verify(search !== null)
        search.destroy()
    }

    function test_sidebar_insets_match_electron() {
        Navigation.sidebarHidden = false
        const shell = Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Layout; SidebarShell { width: 370; height: 600; hasContent: true; footer: [Item { objectName: "insetFooterButton"; height: 40 }] }',
            stage, "insetShell")
        verify(shell !== null)
        const body = findChild(shell, "sidebarBody")
        verify(body !== null)
        compare(body.x, 20)
        compare(body.y, 5)
        compare(body.width, Navigation.sidebarWidth - 40)
        const footerArea = findChild(shell, "sidebarFooterArea")
        const footerSlot = findChild(shell, "sidebarFooter")
        const footerButton = findChild(shell, "insetFooterButton")
        verify(footerArea !== null)
        verify(footerSlot !== null)
        verify(footerButton !== null)
        compare(footerButton.mapToItem(shell, 0, 0).y - footerArea.mapToItem(shell, 0, 0).y, 10)
        compare(footerArea.x, 20)
        compare(footerArea.width, Navigation.sidebarWidth - 40)
        compare(footerArea.y + footerArea.height, shell.height)
        compare(footerSlot.y, 10)
        compare(footerArea.height - (footerSlot.y + footerSlot.height), 10)
        shell.destroy()
        Navigation.sidebarHidden = true
    }

    function test_home_view_shows_canned_grid() {
        const view = suite.make('HomeView { i18n: ctxI18n; settings: ctxSettings; wallpapers: ctxWallpapers; library: ctxLibrary; screens: ctxScreens; playlists: ctxPlaylists; themes: ctxThemes; markup: ctxMarkup; properties: ctxProps }')
        verify(view !== null)
        compare(ctxLibrary.count, 4)
        compare(ctxWallpapers.loading, false)
        compare(ctxWallpapers.workshopPathValid, true)
        compare(ctxWallpapers.wallpaperEnginePathValid, true)
        compare(ctxPlaylists.count, 0)
        const grid = findChild(view, "wallpaperGrid")
        verify(grid !== null)
        compare(grid.active, true)
        const skeleton = findChild(view, "homeLoadingSpinner")
        verify(skeleton !== null)
        compare(skeleton.visible, false, "spinner must hide once cards are loaded")
        view.destroy()
    }

    function test_home_skeleton_shown_while_loading() {
        verify(ctxLoadingWallpapers.loading)
        compare(ctxLoadingLibrary.count, 0)
        const view = suite.make('HomeView { i18n: ctxI18n; settings: ctxSettings; wallpapers: ctxLoadingWallpapers; library: ctxLoadingLibrary; screens: ctxScreens; playlists: ctxPlaylists; themes: ctxThemes; markup: ctxMarkup; properties: ctxProps }')
        verify(view !== null)
        const skeleton = findChild(view, "homeLoadingSpinner")
        verify(skeleton !== null)
        compare(skeleton.visible, true, "spinner must show while loading with no cards yet")
        const grid = findChild(view, "wallpaperGrid")
        verify(grid !== null)
        compare(grid.active, false)
        view.destroy()
    }

    function test_card_skeleton_until_preview_ready() {
        const missing = "file:///definitely/missing/preview.png"
        const gridCard = suite.make('WallpaperCard { index: 0; folderId: "x"; title: "Alpha"; preview: "' + missing + '"; approved: false; isWorkshop: false; previewIsThumb: false; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 }')
        verify(gridCard !== null)
        const gridSkeleton = findChild(gridCard, "cardSkeleton")
        verify(gridSkeleton !== null)
        compare(gridSkeleton.visible, true, "grid card skeleton must show before its preview is ready")
        gridCard.destroy()

        const listCard = suite.make('WallpaperCardList { index: 0; folderId: "x"; title: "Alpha"; preview: "' + missing + '"; approved: false; isWorkshop: true; tags: []; type: ""; previewIsThumb: false; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 }')
        verify(listCard !== null)
        const listSkeleton = findChild(listCard, "cardSkeleton")
        verify(listSkeleton !== null)
        compare(listSkeleton.visible, true, "list card skeleton must show before its preview is ready")
        listCard.destroy()
    }

    function cardSkeleton(card) {
        return card !== null ? findChild(card, "cardSkeleton") : null
    }

    function test_card_shimmer_shows_while_remote_preview_loads() {
        const card = suite.make('WallpaperCard { index: 0; folderId: "x"; title: "Alpha"; preview: "' + ctxDelayedPreviewBaseUrl + 'remote-shimmer.png"; approved: false; isWorkshop: true; previewIsThumb: true; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 }')
        verify(card !== null)
        const skeleton = suite.cardSkeleton(card)
        verify(skeleton !== null)
        compare(skeleton.visible, true, "shimmer must show while the remote preview is loading")
        compare(skeleton.animating, true, "shimmer must animate while the remote preview is loading")
        const band = findChild(skeleton, "cardSkeletonShimmer")
        verify(band !== null, "shimmer band must exist")
        const firstX = band.x
        wait(300)
        const secondX = band.x
        verify(secondX > firstX, "shimmer band must move while loading: firstX=" + firstX + " secondX=" + secondX)
        wait(300)
        verify(band.x > secondX, "shimmer band must keep moving while loading: secondX=" + secondX + " thirdX=" + band.x)
        compare(skeleton.visible, true, "shimmer must still show before the delayed reply arrives")
        tryCompare(card, "imageReady", true, 8000)
        tryCompare(skeleton, "visible", false, 5000)
        compare(skeleton.animating, false, "shimmer must stop once the preview is ready")
        card.destroy()
    }

    function test_card_shimmer_shows_while_local_preview_loads() {
        const card = suite.make('WallpaperCard { index: 0; folderId: "x"; title: "Alpha"; preview: "' + ctxLocalPreviewUrl + '"; approved: false; isWorkshop: false; previewIsThumb: false; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 }')
        verify(card !== null)
        const skeleton = suite.cardSkeleton(card)
        verify(skeleton !== null)
        compare(skeleton.visible, true, "shimmer must show at local load")
        compare(skeleton.animating, true, "shimmer must animate at local load")
        tryCompare(card, "imageReady", true, 8000)
        tryCompare(skeleton, "visible", false, 5000)
        compare(skeleton.animating, false, "shimmer must stop once the local preview is ready")
        card.destroy()
    }

    function test_card_shimmer_stops_offscreen() {
        const grid = Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Features.Wallpaper; GridView { width: 400; height: 200; cellWidth: 180; cellHeight: 180; cacheBuffer: 1000; clip: true; model: 12; delegate: Item { required property int index; width: 180; height: 180; WallpaperCard { index: parent.index; folderId: "x" + parent.index; title: "Alpha"; preview: "' + ctxDelayedPreviewBaseUrl + 'offscreen-" + parent.index + ".png"; approved: false; isWorkshop: true; previewIsThumb: true; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 } } }',
            stage, "shimmerGrid")
        verify(grid !== null)

        const skeletonAt = (predicate) => {
            for (let i = 0; i < grid.count; i++) {
                const delegate = grid.itemAtIndex(i)
                if (delegate === null)
                    continue
                const card = delegate.children[0]
                if (card && predicate(delegate))
                    return suite.cardSkeleton(card)
            }
            return null
        }

        const onScreenSkeleton = () => {
            return skeletonAt(d => d.y < grid.height && d.y + d.height > 0)
        }
        const offScreenSkeleton = () => {
            return skeletonAt(d => d.y >= grid.height)
        }
        tryVerify(() => {
            const onScreen = onScreenSkeleton()
            const offScreen = offScreenSkeleton()
            return onScreen !== null && offScreen !== null && onScreen.visible && onScreen.animating
                && offScreen.visible && !offScreen.animating
        }, 900, "on-screen shimmer must animate while the off-screen shimmer is stopped")

        grid.destroy()
    }

    function makeVirtualGrid() {
        return Qt.createQmlObject('import QtQuick; import LwpeGui.Controls; VirtualGrid { width: 1200; height: 600; itemWidth: 170; itemHeight: 170; gap: 5; padding: 10; model: 200; delegate: Rectangle { width: 170; height: 170 } }', stage, "gridResize")
    }

    function firstVisibleIndex(grid) {
        const view = grid.grid
        const index = view.indexAt(1, view.contentY + 1)
        return index >= 0 ? index : view.indexAt(1, view.contentY + grid.itemHeight / 2)
    }

    function test_virtual_grid_keeps_visible_row_on_resize() {
        const top = suite.makeVirtualGrid()
        waitForRendering(top)
        const topView = top.grid
        compare(top.columns, 6)
        topView.contentY = 0
        wait(50)
        for (const width of [1180, 900, 1300]) {
            top.width = width
            wait(50)
            compare(topView.contentY, 0)
            compare(suite.firstVisibleIndex(top), 0)
        }
        top.destroy()

        const grid = suite.makeVirtualGrid()
        waitForRendering(grid)
        const view = grid.grid
        const anchor = 60
        view.contentY = Math.floor(anchor / grid.columns) * grid.cellHeight
        wait(50)
        compare(suite.firstVisibleIndex(grid), anchor)
        for (const width of [1180, 900, 1300]) {
            grid.width = width
            wait(50)
            const index = suite.firstVisibleIndex(grid)
            compare(Math.floor(index / grid.columns), Math.floor(anchor / grid.columns), "first visible row should stay anchored")
            verify(Math.abs(index - anchor) <= grid.columns, "first visible item should stay within one row")
            verify(view.contentY >= view.originY - view.topMargin, "contentY should stay at or above the top")
            verify(view.contentY <= view.originY + view.contentHeight + view.bottomMargin - view.height, "contentY should stay at or before the end")
        }
        grid.destroy()
    }

    function findChildByProp(parentItem, prop) {
        for (const child of parentItem.children) {
            if (child[prop] !== undefined)
                return child
        }
        return null
    }

    function vCenterGeometry(item, container) {
        const top = item.mapToItem(container, 0, 0).y
        return { top: top, height: item.height, center: top + item.height / 2 }
    }


    function test_toolbar_row_controls_share_vertical_center() {
        const toolbar = suite.make('WallpaperToolbar { width: 1280; i18n: ctxI18n }')
        wait(20)
        const row = toolbar.children[0]
        const viewToggle = suite.findChildByProp(row, "viewMode")
        const sidebarToggle = suite.findChildByProp(row, "buttonSize")
        const selectBox = suite.findChildByProp(row, "options")
        verify(viewToggle !== null, "ViewToggle must be in the toolbar row")
        verify(sidebarToggle !== null, "SidebarToggle must be in the toolbar row")
        verify(selectBox !== null, "sort Select must be in the toolbar row")

        const viewGeo = suite.vCenterGeometry(viewToggle, toolbar)
        const sidebarGeo = suite.vCenterGeometry(sidebarToggle, toolbar)
        const selectGeo = suite.vCenterGeometry(selectBox, toolbar)

        const target = Theme.toolbarControlHeight
        compare(viewGeo.height, target, "ViewToggle height")
        compare(sidebarGeo.height, target, "SidebarToggle height")
        verify(Math.abs(viewGeo.center - sidebarGeo.center) <= 1,
            "ViewToggle and SidebarToggle centers differ: " + viewGeo.center + " vs " + sidebarGeo.center)
        verify(Math.abs(selectGeo.center - sidebarGeo.center) <= 1,
            "Select and SidebarToggle centers differ: " + selectGeo.center + " vs " + sidebarGeo.center)
        toolbar.destroy()
    }

    function test_standalone_view_toggle_matches_toolbar_height() {
        const toggle = Qt.createQmlObject('import QtQuick; import LwpeGui.Controls; ViewToggle { viewMode: "grid" }', suite, "gallery")
        wait(20)
        compare(toggle.height, Theme.toolbarControlHeight)
        const pillGeo = suite.vCenterGeometry(toggle.activeItem, toggle)
        verify(Math.abs(pillGeo.center - toggle.height / 2) <= 1, "standalone pill not centered")
        toggle.destroy()
    }

    function test_view_toggle_pill_is_centered_in_capsule() {
        const toolbar = suite.make('WallpaperToolbar { width: 1280; i18n: ctxI18n }')
        wait(20)
        const viewToggle = suite.findChildByProp(toolbar.children[0], "viewMode")
        verify(viewToggle !== null)
        const pill = viewToggle.activeItem
        verify(pill !== null, "selected pill must exist")

        const pillGeo = suite.vCenterGeometry(pill, viewToggle)
        const capsuleCenter = viewToggle.height / 2
        verify(Math.abs(pillGeo.center - capsuleCenter) <= 1,
            "pill center " + pillGeo.center + " vs capsule center " + capsuleCenter)
        toolbar.destroy()
    }

    function rectIn(item, container) {
        const point = item.mapToItem(container, 0, 0)
        return { x: point.x, y: point.y, width: item.width, height: item.height }
    }

    function findByObjectName(item, name) {
        if (item.objectName === name)
            return item
        for (const child of item.children) {
            const found = suite.findByObjectName(child, name)
            if (found !== null)
                return found
        }
        return null
    }

    function contentRectIn(active, container) {
        let rect = null
        function walk(item) {
            const isIcon = item.name !== undefined
            const isLabel = !isIcon && item.text !== undefined && item.text !== ""
            if ((isIcon || isLabel) && item.visible) {
                const part = suite.rectIn(item, container)
                if (rect === null) {
                    rect = { x: part.x, y: part.y, width: part.width, height: part.height }
                } else {
                    const right = Math.max(rect.x + rect.width, part.x + part.width)
                    const bottom = Math.max(rect.y + rect.height, part.y + part.height)
                    rect.x = Math.min(rect.x, part.x)
                    rect.y = Math.min(rect.y, part.y)
                    rect.width = right - rect.x
                    rect.height = bottom - rect.y
                }
            }
            for (const child of item.children)
                walk(child)
        }
        for (const child of active.children)
            walk(child)
        return rect
    }

    function verifyCapsuleGeometry(capsule, label) {
        const active = capsule.activeItem
        verify(active !== null && active.width > 0, label + ": active item must exist")
        const indicator = suite.findByObjectName(capsule, "capsuleIndicator")
        verify(indicator !== null, label + ": indicator must exist")

        const itemRect = suite.rectIn(active, capsule)
        const indicatorRect = suite.rectIn(indicator, capsule)
        verify(Math.abs(indicatorRect.x - itemRect.x) <= 1 && Math.abs(indicatorRect.y - itemRect.y) <= 1
            && Math.abs(indicatorRect.width - itemRect.width) <= 1 && Math.abs(indicatorRect.height - itemRect.height) <= 1,
            label + ": indicator (" + indicatorRect.x + "," + indicatorRect.y + " " + indicatorRect.width + "x" + indicatorRect.height
            + ") must match active item (" + itemRect.x + "," + itemRect.y + " " + itemRect.width + "x" + itemRect.height + ")")

        const content = suite.contentRectIn(active, capsule)
        verify(content !== null, label + ": active content must exist")
        const leftGap = content.x - itemRect.x
        const rightGap = itemRect.x + itemRect.width - (content.x + content.width)
        verify(Math.abs(leftGap - rightGap) <= 1,
            label + ": content must be centred in item (left " + leftGap + " vs right " + rightGap + ")")

        const inset = capsule.capsulePadding + capsule.borderWidth
        verify(Math.abs(itemRect.height - (capsule.height - inset * 2)) <= 1,
            label + ": item height " + itemRect.height + " must fill capsule height " + capsule.height + " minus padding")

        const topGap = itemRect.y - capsule.borderWidth
        const bottomGap = capsule.height - (itemRect.y + itemRect.height) - capsule.borderWidth
        verify(Math.abs(topGap - bottomGap) <= 1 && Math.abs(topGap - capsule.capsulePadding) <= 1,
            label + ": top gap " + topGap + " and bottom gap " + bottomGap + " must equal capsule padding " + capsule.capsulePadding)

        if (active.modelData.id === capsule.options[0].id) {
            verify(Math.abs(itemRect.x - capsule.borderWidth - capsule.capsulePadding) <= 1,
                label + ": left gap must equal capsule padding")
        } else {
            const rightGapToBorder = capsule.width - (itemRect.x + itemRect.width) - capsule.borderWidth
            verify(Math.abs(rightGapToBorder - capsule.capsulePadding) <= 1,
                label + ": right gap " + rightGapToBorder + " must equal capsule padding " + capsule.capsulePadding)
        }
    }

    function test_view_toggle_pill_matches_item_with_even_gaps() {
        const toolbar = suite.make('WallpaperToolbar { width: 1280; i18n: ctxI18n }')
        const viewToggle = suite.findChildByProp(toolbar.children[0], "viewMode")
        verify(viewToggle !== null, "ViewToggle must be in the toolbar row")

        tryVerify(() => viewToggle.activeItem !== null && viewToggle.activeItem.width > 0, 1000, "active item after first frame")
        wait(20)
        suite.verifyCapsuleGeometry(viewToggle, "first frame")

        wait(1000)
        suite.verifyCapsuleGeometry(viewToggle, "after fonts settle")

        const indicator = suite.findByObjectName(viewToggle, "capsuleIndicator")
        indicator.layer.enabled = false
        let grabbed = false
        viewToggle.grabToImage((result) => {
            result.saveToFile("build/probe/viewtoggle/viewtoggle.png")
            indicator.layer.enabled = true
            grabbed = true
        }, Qt.size(viewToggle.width * 4, viewToggle.height * 4))
        tryVerify(() => grabbed, 5000, "view toggle grab must finish")

        viewToggle.viewMode = "list"
        wait(400)
        suite.verifyCapsuleGeometry(viewToggle, "list selected")

        viewToggle.options = [{ id: "grid", label: "GridLongerLabel", icon: "grid_view" }, { id: "list", label: "ListLonger", icon: "view_list" }]
        wait(400)
        tryVerify(() => viewToggle.activeItem !== null && viewToggle.activeItem.width > 0, 1000, "active item after text change")
        suite.verifyCapsuleGeometry(viewToggle, "after text change")

        viewToggle.height = Theme.toolbarControlHeight + 12
        wait(100)
        suite.verifyCapsuleGeometry(viewToggle, "fixed taller height")
        toolbar.destroy()
    }

    function test_standalone_capsule_natural_height_fills_pill() {
        const capsule = Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Controls; SlidingCapsule {'
            + ' options: [{ id: "grid", label: "Grid", icon: "grid_view" }, { id: "list", label: "List", icon: "view_list" }]; selectedId: "grid" }',
            stage, "naturalCapsule")
        tryVerify(() => capsule.activeItem !== null && capsule.activeItem.width > 0, 1000, "active item must exist")
        wait(50)
        verify(Math.abs(capsule.height - capsule.implicitHeight) <= 1,
            "natural capsule height " + capsule.height + " must follow implicitHeight " + capsule.implicitHeight)
        suite.verifyCapsuleGeometry(capsule, "standalone natural height")
        capsule.destroy()
    }

    function makeHomeView(mode) {
        const view = suite.make('HomeView { i18n: ctxI18n; settings: ctxSettings; wallpapers: ctxWallpapers; library: ctxLibrary; screens: ctxScreens; playlists: ctxPlaylists; themes: ctxThemes; markup: ctxMarkup; properties: ctxProps; viewMode: "' + mode + '" }')
        waitForRendering(view)
        return view
    }

    function collectCards(item, found) {
        if (item.folderId !== undefined && item.activated !== undefined)
            found.push(item)
        for (const child of item.children)
            suite.collectCards(child, found)
        return found
    }

    function firstVisibleCard(view) {
        const card = suite.collectCards(view, []).find(c => c.visible && c.width > 0 && c.height > 0)
        verify(card !== undefined, "no visible wallpaper card")
        return card
    }

    function spyOn(target, signalName) {
        const spy = Qt.createQmlObject('import QtTest; SignalSpy { }', stage, "spy")
        spy.target = target
        spy.signalName = signalName
        return spy
    }

    function checkRightClickOpensMenu(mode) {
        const view = suite.makeHomeView(mode)
        const card = suite.firstVisibleCard(view)
        const menu = Qt.createQmlObject('import LwpeGui.Controls; ContextMenu { }', stage, "menu")
        const previous = Overlays.contextMenu
        Overlays.contextMenu = menu
        const rightClicks = suite.spyOn(card, "contextMenuRequested")

        mouseClick(card, card.width / 2, card.height / 2, Qt.RightButton)

        compare(rightClicks.count, 1, mode + " card did not receive the right click")
        tryVerify(() => menu.opened, 1000, mode + " right click should open the context menu")
        verify(menu.items.length > 0, mode + " context menu has no items")

        Overlays.contextMenu = previous
        menu.destroy()
        view.destroy()
    }

    function test_grid_card_right_click_opens_context_menu() {
        suite.checkRightClickOpensMenu("grid")
    }

    function test_list_card_right_click_opens_context_menu() {
        suite.checkRightClickOpensMenu("list")
    }

    function test_card_left_and_double_click_do_not_open_menu() {
        for (const mode of ["grid", "list"]) {
            const view = suite.makeHomeView(mode)
            const card = suite.firstVisibleCard(view)
            const menu = Qt.createQmlObject('import LwpeGui.Controls; ContextMenu { }', stage, "menu")
            const previous = Overlays.contextMenu
            Overlays.contextMenu = menu
            const activations = suite.spyOn(card, "activated")
            const doubleActivations = suite.spyOn(card, "doubleActivated")

            mouseClick(card, card.width / 2, card.height / 2, Qt.LeftButton)
            compare(activations.count, 1, mode + " left click should activate the card")
            verify(!menu.opened, mode + " left click must not open the context menu")

            mouseDoubleClickSequence(card, card.width / 2, card.height / 2, Qt.LeftButton)
            compare(doubleActivations.count, 1, mode + " double click should double-activate the card")
            verify(!menu.opened, mode + " double click must not open the context menu")

            Overlays.contextMenu = previous
            menu.destroy()
            view.destroy()
        }
    }

    function collectVisibleTexts(item, ancestorsVisible, out) {
        const visible = ancestorsVisible && item.visible
        if (visible && item.text !== undefined && item.text !== "")
            out.push(item.text)
        for (const child of item.children)
            suite.collectVisibleTexts(child, visible, out)
        return out
    }

    function effectiveColorLuminance(color) {
        return (0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b) * color.a
    }

    function test_view_switch_tokens_match_electron() {
        Theme.performanceMode = false
        compare(Theme.durationViewSwitch, 200)
        compare(Theme.delayViewSwitchEnter, 200)
        compare(Theme.viewSwitchFlyOffset, 20)
    }

    function test_local_list_card_hides_author_stats_and_shows_preview() {
        const card = suite.make('WallpaperCardList { index: 0; folderId: "12345"; title: "Local One"; preview: "' + ctxLocalPreviewUrl + '"; approved: false; isWorkshop: true; tags: []; type: "scene"; previewIsThumb: false; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 }')
        verify(card !== null)
        const preview = findChild(card, "previewImage")
        verify(preview !== null, "list card preview item must exist")
        tryVerify(() => preview.status === Image.Ready && preview.opacity > 0.99, 8000, "local list preview must become ready and revealed")
        const texts = suite.collectVisibleTexts(card, true, [])
        verify(!texts.includes("Unknown"), "local row must not show Unknown author: " + texts.join(","))
        verify(!texts.includes("0"), "local row must not show 0 stats: " + texts.join(","))
        card.destroy()
    }

    function test_list_card_hover_out_has_no_brightness_overshoot() {
        const card = suite.make('WallpaperCardList { index: 0; folderId: "x"; title: "Alpha"; preview: ""; approved: false; isWorkshop: false; tags: []; type: "scene"; previewIsThumb: false; poster: ""; strip: ""; stripFrameWidth: 0; stripFrameHeight: 0; stripFrameCount: 0; stripFrameDurationMs: 0; stripLoopCount: 0 }')
        verify(card !== null)
        waitForRendering(card)
        const overlay = findChild(card, "hoverOverlay")
        verify(overlay !== null, "hover overlay must exist")
        mouseMove(card, card.width / 2, card.height / 2)
        tryVerify(() => overlay.opacity > 0.99, 2000, "hover overlay must fade in")
        const hoveredLum = suite.effectiveColorLuminance(card.color)
        const hoveredOverlay = overlay.opacity
        mouseMove(suite, 10, 500)
        let maxLum = hoveredLum
        let maxOverlay = hoveredOverlay
        for (let i = 0; i < 20; i++) {
            wait(16)
            maxLum = Math.max(maxLum, suite.effectiveColorLuminance(card.color))
            maxOverlay = Math.max(maxOverlay, overlay.opacity)
        }
        wait(400)
        const normalLum = suite.effectiveColorLuminance(card.color)
        verify(maxOverlay <= hoveredOverlay + 0.01, "hover overlay overshot on leave: max=" + maxOverlay)
        verify(maxLum <= Math.max(hoveredLum, normalLum) * 1.01 + 0.01,
            "row colour overshot on leave: max=" + maxLum + " hovered=" + hoveredLum + " normal=" + normalLum)
        card.destroy()
    }
}
