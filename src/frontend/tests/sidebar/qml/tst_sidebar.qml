import QtQuick
import QtTest
import LwpeGui.Features.Sidebar
import LwpeGui.Layout

TestCase {
    id: suite

    name: "Sidebar"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    // ============================
    // Config
    // ============================
    readonly property string folderId: "local-alpha"
    readonly property string workshopId: "3000000001"
    readonly property var tokens: ctxThemes.tokensFor("", false)
    readonly property var localWallpaper: ({
        id: suite.folderId,
        installDate: 1700000100,
        isWorkshop: false,
        projectData: {
            title: "Alpha",
            type: "Scene",
            version: "1.2",
            contentrating: "Everyone",
            description: "[b]Bold[/b] text<script>alert(1)</script>"
        }
    })

    readonly property int rowSidebarWidth: 360
    readonly property var rowPalette: [
        [114, 147, 192], [200, 60, 60], [60, 180, 90], [230, 200, 70],
        [150, 90, 200], [40, 40, 40], [240, 240, 240], [90, 160, 220]
    ]

    // ============================
    // State
    // ============================
    QtObject {
        id: store

        property var subscribed: []
        property var unsubscribed: []

        function stateFor(fileId) {
            return {isSubscribed: false, isDownloaded: false, isDownloading: false, percent: 0}
        }

        function subscribe(fileId) {
            store.subscribed.push(fileId)
        }

        function unsubscribe(fileId) {
            store.unsubscribed.push(fileId)
        }
    }

    readonly property var fullWallpaper: ({
        id: "2901582518",
        isWorkshop: true,
        installDate: 1700000200,
        folderPath: "/library/workshop/content/431960/2901582518",
        folderSize: 1572864,
        projectData: {
            title: "Full Scene",
            description: "[b]Bold[/b] text",
            file: "scene.json",
            version: "4",
            workshopid: "2901582518",
            type: "scene",
            contentrating: "everyone",
            tags: ["Anime", "Night"],
            approved: true
        }
    })
    readonly property var bareWallpaper: ({
        id: "bare-folder",
        isWorkshop: false,
        installDate: 0,
        folderSize: 0,
        projectData: {title: "Bare"}
    })

    Item {
        id: stage

        anchors.fill: parent
    }

    LocalWallpaperContent {
        id: localContent

        width: 300
        wallpaper: suite.fullWallpaper
        tokens: suite.tokens
        i18n: ctxI18n
        markup: ctxMarkup
        properties: null
        parent: stage
    }

    ApplyButton {
        id: applyButton

        width: 300
        tokens: suite.tokens
        screens: ctxScreens
        i18n: ctxI18n
        wallpaperId: suite.folderId
        isWorkshop: false
        workshop: store
        parent: stage
    }

    WorkshopActions {
        id: workshopActions

        width: 300
        tokens: suite.tokens
        i18n: ctxI18n
        workshop: store
        wallpaperId: suite.workshopId
        isWorkshop: true
        canSubscribe: true
        steamRunning: true
        parent: stage
    }

    Loader {
        id: propsLoader

        active: false
        sourceComponent: WallpaperProperties {
            width: 300
            properties: ctxProps
            wallpaperId: suite.folderId
            tokens: suite.tokens
            i18n: ctxI18n
        }
    }

    // ============================
    // Helpers
    // ============================
    Component {
        id: rowComponent

        WallpaperPropertyRow {}
    }

    Component {
        id: infoRowComponent

        SidebarInfoRow {}
    }

    Column {
        id: rowHost

        width: suite.rowSidebarWidth
    }

    function findNamed(item, name) {
        if (item.objectName === name)
            return item
        for (const child of item.children) {
            const found = suite.findNamed(child, name)
            if (found !== null)
                return found
        }
        return null
    }

    // ============================
    // Tests
    // ============================
    function test_local_content_shows_every_field() {
        compare(suite.findNamed(localContent, "info-size").value !== "", true)
        compare(suite.findNamed(localContent, "info-file").value, "scene.json")
        compare(suite.findNamed(localContent, "info-type").value, "Scene")
        compare(suite.findNamed(localContent, "info-version").value, "4")
        compare(suite.findNamed(localContent, "info-rating").value, "Everyone")
        compare(suite.findNamed(localContent, "info-workshop-id").value, "2901582518")
        verify(suite.findNamed(localContent, "info-approved").visible)
        verify(suite.findNamed(localContent, "info-installed").visible)
        verify(suite.findNamed(localContent, "tag-Anime") !== null)
        verify(suite.findNamed(localContent, "tag-Night") !== null)
        compare(localContent.descriptionMarkdown, "**Bold** text")
        verify(localContent.height > 0)
    }

    function test_sidebar_tag_chip_text_is_centered() {
        const chip = suite.findNamed(localContent, "tag-Anime")
        verify(chip !== null, "tag chip should exist")
        const label = suite.findNamed(chip, "pill-label")
        verify(label !== null, "chip label should exist")
        const left = label.mapToItem(chip, 0, 0).x
        const right = chip.width - left - label.width
        verify(Math.abs(left - right) <= 1, "chip text insets should match: left " + left + " right " + right)
    }

    function test_property_rows_do_not_overlap_at_sidebar_width() {
        const specs = [
            {name: "theme", type: "color", label: "Theme Color", value: "0.447 0.576 0.753"},
            {name: "audio", type: "color", label: "Audio bar color", value: "1 1 1"},
            {name: "scene", type: "combolist", label: "Snow", value: "a", options: [{label: "A", value: "a"}]},
            {name: "pulse", type: "boolean", label: "Moon / pulse", value: "1"}
        ]
        const colorTokens = Object.assign({}, suite.tokens, {palette: suite.rowPalette})
        const rows = specs.map((spec, index) => rowComponent.createObject(rowHost, {
            name: spec.name,
            type: spec.type,
            header: "",
            label: spec.label,
            note: "",
            showRow: true,
            stacked: false,
            value: spec.value,
            hasSaved: false,
            min: 0,
            max: 1,
            step: 0.1,
            options: spec.options ?? [],
            last: index === specs.length - 1,
            wallpaperId: suite.folderId,
            tokens: colorTokens,
            properties: ctxProps
        }))
        wait(0)

        for (let i = 0; i < rows.length - 1; i++)
            verify(rows[i].y + rows[i].height <= rows[i + 1].y, "row " + specs[i].name + " overlaps " + specs[i + 1].name)

        for (let i = 0; i < rows.length; i++) {
            if (specs[i].type !== "color")
                continue
            const picker = suite.findNamed(rows[i], "color-" + specs[i].name)
            verify(picker !== null)
            const pickerBottom = picker.mapToItem(rows[i], 0, picker.height).y
            verify(pickerBottom <= rows[i].height, "swatches of " + specs[i].name + " leave their row")
        }
    }

    function test_local_content_hides_missing_fields() {
        localContent.wallpaper = suite.bareWallpaper
        verify(!suite.findNamed(localContent, "info-size").visible)
        verify(!suite.findNamed(localContent, "info-file").visible)
        verify(!suite.findNamed(localContent, "info-version").visible)
        verify(!suite.findNamed(localContent, "info-rating").visible)
        verify(!suite.findNamed(localContent, "info-workshop-id").visible)
        verify(!suite.findNamed(localContent, "info-approved").visible)
        verify(!suite.findNamed(localContent, "info-installed").visible)
        localContent.wallpaper = suite.fullWallpaper
    }

    function test_markup_strips_script_and_converts_bbcode() {
        compare(ctxMarkup.toMarkdown("[b]Bold[/b]<script>alert(1)</script>"), "**Bold**")
        compare(ctxMarkup.toMarkdown("[url=javascript:x]bad[/url]"), "bad")
    }

    function test_components_instantiate() {
        verify(applyButton.width === 300)
        verify(workshopActions.visible)
        verify(workshopActions.height > 0)
        compare(suite.localWallpaper.id, suite.folderId)
    }

    function test_apply_calls_set_wallpaper() {
        ctxScreens.refresh()
        const screensRequest = ctxProbe.next()
        compare(screensRequest.method, "get-screens")
        ctxProbe.reply(screensRequest, {success: true, screens: ["DP-1"]})
        const configRequest = ctxProbe.next()
        compare(configRequest.method, "get-config")
        ctxProbe.reply(configRequest, {screens: [], cloneMode: false, spanMode: false})
        tryCompare(ctxScreens, "count", 1)

        applyButton.click()
        const request = ctxProbe.next()
        compare(request.method, "set-wallpaper")
        compare(request.params.id, suite.folderId)
    }

    function test_property_change_saves_and_reset_restores() {
        propsLoader.active = true
        const panel = propsLoader.item
        verify(panel !== null)

        const configRequest = ctxProbe.next()
        compare(configRequest.method, "get-config")
        ctxProbe.reply(configRequest, {wallpaperProperties: {}})
        const projectRequest = ctxProbe.next()
        compare(projectRequest.method, "get-wallpaper-project-data")
        compare(projectRequest.params.id, suite.folderId)
        ctxProbe.reply(projectRequest, {
            success: true,
            properties: {
                speed: {type: "slider", text: "Speed", value: 1, min: 0, max: 5, step: 0.5, order: 0},
                enabled: {type: "bool", text: "Enabled", value: true, order: 1}
            }
        })
        tryCompare(ctxProps, "loading", false)
        compare(ctxProps.count, 2)

        const slider = suite.findNamed(panel, "slider-speed")
        verify(slider !== null)
        slider.value = 3
        const saveSpeed = ctxProbe.next()
        compare(saveSpeed.method, "save-wallpaper-property")
        compare(saveSpeed.params.key, "speed")
        compare(saveSpeed.params.value, "3")

        const toggle = suite.findNamed(panel, "toggle-enabled")
        verify(toggle !== null)
        toggle.click()
        const saveToggle = ctxProbe.next()
        compare(saveToggle.method, "save-wallpaper-property")
        compare(saveToggle.params.key, "enabled")
        compare(saveToggle.params.value, "0")

        mouseClick(suite.findNamed(panel, "reset-speed"))
        const resetSpeed = ctxProbe.next()
        compare(resetSpeed.method, "reset-wallpaper-property")
        compare(resetSpeed.params.key, "speed")

        mouseClick(suite.findNamed(panel, "reset-all"))
        const resetAll = ctxProbe.next()
        compare(resetAll.method, "reset-wallpaper-properties")
        compare(resetAll.params.id, suite.folderId)
        propsLoader.active = false
    }

    function test_info_row_long_value_elides_without_overlapping_label() {
        let longValue = ""
        for (let i = 0; i < 200; i++)
            longValue += "x"
        const row = infoRowComponent.createObject(rowHost, {
            tokens: suite.tokens,
            label: "File",
            value: longValue
        })
        verify(row !== null)
        wait(0)
        const label = suite.findNamed(row, "info-label")
        const value = suite.findNamed(row, "info-value")
        verify(label !== null, "info label should exist")
        verify(value !== null, "info value should exist")
        const labelLeft = label.mapToItem(row, 0, 0).x
        const valueLeft = value.mapToItem(row, 0, 0).x
        verify(labelLeft + label.width <= valueLeft, "label and value rects intersect: label right " + (labelLeft + label.width) + " value left " + valueLeft)
        compare(value.elide, Text.ElideMiddle)
        verify(value.truncated, "long value should be elided")
        verify(!label.truncated, "label must not be truncated")
        verify(label.width >= label.implicitWidth - 1, "label text is clipped: width " + label.width + " implicit " + label.implicitWidth)
        verify(value.width > 0 && value.width < row.width, "value should take the remaining width")
        row.destroy()
    }

    function makeSwapShell() {
        return Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Layout; SidebarShell { id: shell; width: 370; height: 600; hasContent: true; contentKey: "A"; content: [Text { objectName: "swapTitle"; text: shell.displayedContentKey; width: 300; height: 40 }] }',
            stage, "swapShell")
    }

    function settleSwapShell(shell, swapItem) {
        tryVerify(() => shell.displayedContentKey === "A" && shell.swapPhase === "idle" && swapItem.opacity === 1, 3000)
    }

    function stepFrames(shell, count) {
        for (let i = 0; i < count; i++) {
            waitForRendering(shell)
            wait(16)
        }
    }

    function collectSwapFrames(shell, title, swapItem) {
        const frames = []
        for (let i = 0; i < 400; i++) {
            waitForRendering(shell)
            wait(16)
            frames.push({title: title.text, opacity: swapItem.opacity, phase: shell.swapPhase})
            if (shell.swapPhase === "idle" && swapItem.opacity === 1 && title.text === shell.contentKey)
                break
        }
        return frames
    }

    function test_selection_fades_out_before_showing_new_content() {
        const wasHidden = Navigation.sidebarHidden
        Navigation.sidebarHidden = false
        const shell = suite.makeSwapShell()
        verify(shell !== null)
        const title = findChild(shell, "swapTitle")
        const swapItem = findChild(shell, "sidebarSwapItem")
        verify(title !== null && swapItem !== null)
        suite.settleSwapShell(shell, swapItem)
        compare(title.text, "A")

        shell.contentKey = "B"
        const frames = suite.collectSwapFrames(shell, title, swapItem)
        let outMid = 0
        let bWhileOut = 0
        let inMid = 0
        for (const frame of frames) {
            if (frame.title === "A" && frame.opacity > 0.001 && frame.opacity < 0.999 && frame.phase === "out")
                outMid++
            if (frame.title === "B" && frame.phase === "out")
                bWhileOut++
            if (frame.title === "B" && frame.opacity > 0.001 && frame.opacity < 0.999 && frame.phase === "in")
                inMid++
        }
        verify(outMid >= 3, "A should fade out over >= 3 frames, got " + outMid + " frames " + JSON.stringify(frames))
        compare(bWhileOut, 0, "B must not show before A reaches opacity 0")
        verify(inMid >= 3, "B should fade in over >= 3 frames, got " + inMid)
        compare(title.text, "B")
        compare(swapItem.opacity, 1)
        compare(shell.swapPhase, "idle")
        shell.destroy()
        Navigation.sidebarHidden = wasHidden
    }

    function test_rapid_selections_end_on_last_without_stale_content() {
        const wasHidden = Navigation.sidebarHidden
        Navigation.sidebarHidden = false
        const shell = suite.makeSwapShell()
        verify(shell !== null)
        const title = findChild(shell, "swapTitle")
        const swapItem = findChild(shell, "sidebarSwapItem")
        verify(title !== null && swapItem !== null)
        suite.settleSwapShell(shell, swapItem)

        shell.contentKey = "B"
        suite.stepFrames(shell, 4)
        shell.contentKey = "C"
        suite.stepFrames(shell, 4)
        shell.contentKey = "D"
        const frames = suite.collectSwapFrames(shell, title, swapItem)
        for (const frame of frames) {
            verify(frame.title !== "B" && frame.title !== "C", "stale content showed during rapid selections: " + frame.title)
            verify(!(frame.phase === "out" && frame.title !== "A"), "content switched before fade-out finished: " + JSON.stringify(frame))
        }
        compare(title.text, "D")
        compare(shell.displayedContentKey, "D")
        compare(swapItem.opacity, 1)
        compare(shell.swapPhase, "idle")
        shell.destroy()
        Navigation.sidebarHidden = wasHidden
    }

    function test_hiding_sidebar_animates_width_and_reopen_reverses() {
        const wasHidden = Navigation.sidebarHidden
        Navigation.sidebarHidden = false
        const shell = Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Layout; SidebarShell { id: shell; height: 600; hasContent: true; contentKey: "A"; content: [Text { objectName: "swapTitle"; text: shell.displayedContentKey; width: 300; height: 40 }] }',
            stage, "closeShell")
        verify(shell !== null)
        const swapItem = findChild(shell, "sidebarSwapItem")
        const panel = findChild(shell, "sidebarPanel")
        verify(swapItem !== null && panel !== null)
        suite.settleSwapShell(shell, swapItem)
        const fullWidth = Navigation.sidebarWidth + shell.marginLeft
        tryVerify(() => Math.abs(shell.width - fullWidth) <= 1, 3000)

        Navigation.sidebarHidden = true
        const closeFrames = []
        for (let i = 0; i < 400; i++) {
            waitForRendering(shell)
            wait(16)
            closeFrames.push({width: shell.width, displayed: shell.displayedContentKey, panelVisible: panel.visible})
            if (shell.width <= 0.01)
                break
        }
        let closeMid = 0
        for (const frame of closeFrames) {
            if (frame.width > 0.01 && frame.width < fullWidth - 0.01) {
                closeMid++
                compare(frame.displayed, "A", "content must stay during close: " + JSON.stringify(frame))
                verify(frame.panelVisible, "panel must stay painted during close: " + JSON.stringify(frame))
            }
        }
        verify(closeMid >= 3, "close should animate over >= 3 frames, got " + closeMid + " frames " + JSON.stringify(closeFrames))
        verify(shell.width <= 0.01, "sidebar should finish closed, got width " + shell.width)
        verify(!panel.visible, "panel must hide once close finishes")

        Navigation.sidebarHidden = false
        tryVerify(() => Math.abs(shell.width - fullWidth) <= 1, 3000)
        Navigation.sidebarHidden = true
        suite.stepFrames(shell, 4)
        verify(shell.width > 0.01 && shell.width < fullWidth - 0.01, "expected a mid-close width, got " + shell.width)
        const midWidth = shell.width
        Navigation.sidebarHidden = false
        const reopenFrames = []
        for (let i = 0; i < 400; i++) {
            waitForRendering(shell)
            wait(16)
            reopenFrames.push({width: shell.width, displayed: shell.displayedContentKey})
            if (Math.abs(shell.width - fullWidth) <= 0.01)
                break
        }
        verify(reopenFrames.some(frame => frame.width > midWidth && frame.width < fullWidth - 0.01),
            "reopen should grow back through intermediate widths: " + JSON.stringify(reopenFrames))
        for (const frame of reopenFrames) {
            verify(frame.width > 0.01, "reopen from mid-close must not collapse to 0: " + JSON.stringify(frame))
            compare(frame.displayed, "A")
        }
        verify(Math.abs(shell.width - fullWidth) <= 0.01, "sidebar should finish reopened, got width " + shell.width)
        shell.destroy()
        Navigation.sidebarHidden = wasHidden
    }
}
