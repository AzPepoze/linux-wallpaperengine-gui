import QtQuick
import QtTest
import LwpeGui.Controls
import LwpeGui.Theme

TestCase {
    id: suite

    name: "Controls"
    width: 800
    height: 600
    when: windowShown
    visible: true

    readonly property var controlNames: [
        "Icon", "Button", "Toggle", "ToggleButton", "Select", "Input", "Range",
        "SettingItem", "SlidingCapsule", "ViewToggle", "SidebarToggle", "ResizeHandle",
        "StatusState", "Refresh", "Collapse", "ContextMenu", "Toast", "ApplyToast",
        "ListEditor", "PathListEditor", "ColorPicker", "CopyableCode", "Browse",
        "VirtualGrid", "VirtualList", "SmoothWheelScroll", "AppScrollBar", "EdgeFadeMask",
        "Spinner", "LoadingSkeleton"
    ]

    function init() {
        Theme.scrollSpeed = 1
    }

    Item {
        id: stage

        anchors.fill: parent
        visible: true
    }

    function make(qml) {
        return Qt.createQmlObject("import QtQuick; import LwpeGui.Controls; " + qml, stage, "dyn")
    }

    function notchPx() {
        return Theme.wheelNotchPx * Theme.scrollSpeed
    }

    function test_spinner_and_skeleton_use_theme_tokens() {
        Theme.performanceMode = false
        const spinner = suite.make("Spinner { }")
        verify(spinner !== null)
        compare(spinner.spinnerSize, Theme.spinnerSize)
        compare(spinner.thickness, Theme.spinnerThickness)
        compare(spinner.rotationDuration, Theme.durationSpinner)
        spinner.destroy()

        const skeleton = suite.make("LoadingSkeleton { width: 120; height: 80 }")
        verify(skeleton !== null)
        compare(skeleton.radius, Theme.radiusMd)
        compare(skeleton.animating, true)
        skeleton.visible = false
        compare(skeleton.animating, false)
        skeleton.destroy()

        compare(Theme.durationShimmer, 1400)
        Theme.performanceMode = true
        compare(Theme.durationShimmer, 0)
        Theme.performanceMode = false
    }

    function test_defaults_instantiate() {
        for (const name of suite.controlNames) {
            const item = suite.make(name + " {}")
            verify(item !== null, name + " should instantiate with defaults")
            item.destroy()
        }
    }

    function test_status_state_is_centered_without_background() {
        Theme.performanceMode = true
        const host = Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Controls; import LwpeGui.Theme; Item { width: 800; height: 600; '
            + 'StatusState { objectName: "status"; anchors.centerIn: parent; severity: "warn"; title: "Careful"; message: "Something needs attention here." } }',
            stage, "statusHost")
        verify(host !== null)
        waitForItemPolished(host)
        const status = findChild(host, "status")
        verify(status !== null, "StatusState must exist")
        const center = status.mapToItem(host, status.width / 2, status.height / 2)
        verify(Math.abs(center.x - host.width / 2) <= 1, "StatusState center x " + center.x + " vs " + host.width / 2)
        verify(Math.abs(center.y - host.height / 2) <= 1, "StatusState center y " + center.y + " vs " + host.height / 2)
        compare(status.color, undefined, "StatusState root must not be a filled background")
        const badge = findChild(status, "statusBadge")
        verify(badge !== null)
        compare(badge.width, status.badgeSize)
        compare(badge.height, status.badgeSize)
        verify(badge.width < host.width && badge.height < host.height, "badge must be only the icon circle, not a container")
        host.destroy()
        Theme.performanceMode = false
    }

    function test_status_state_severity_colours_and_icons() {
        Theme.performanceMode = true
        const cases = [
            { severity: "info", color: Theme.btnPrimaryBg, icon: "info" },
            { severity: "warn", color: Theme.warnBg, icon: "warning" },
            { severity: "error", color: Theme.errorBg, icon: "error" }
        ]
        for (const testCase of cases) {
            const state = suite.make('StatusState { severity: "' + testCase.severity + '"; title: "T" }')
            verify(state !== null)
            compare(state.severityColor, testCase.color, testCase.severity + " severity colour")
            compare(state.icon, testCase.icon, testCase.severity + " default icon")
            const badge = findChild(state, "statusBadge")
            compare(badge.color, Qt.alpha(testCase.color, state.badgeAlpha), testCase.severity + " badge fill")
            const icon = findChild(state, "statusIcon")
            compare(icon.color, testCase.color, testCase.severity + " icon colour")
            compare(icon.width, state.iconSize)
            const spinner = findChild(state, "statusSpinner")
            compare(spinner.visible, false, testCase.severity + " spinner hidden when not busy")
            compare(icon.visible, true)
            state.busy = true
            compare(spinner.visible, true, testCase.severity + " spinner replaces icon when busy")
            compare(icon.visible, false)
            state.destroy()
        }
        Theme.performanceMode = false
    }

    function test_status_state_button_only_with_action_text() {
        Theme.performanceMode = true
        const noAction = suite.make('StatusState { title: "T" }')
        const hiddenButton = findChild(noAction, "statusActionButton")
        verify(hiddenButton !== null)
        compare(hiddenButton.visible, false, "no button without actionText")

        const errorState = suite.make('StatusState { severity: "error"; title: "Boom"; actionText: "Retry" }')
        const errorButton = findChild(errorState, "statusActionButton")
        verify(errorButton !== null)
        compare(errorButton.visible, true)
        compare(errorButton.variant, "danger", "error surfaces use the danger button")
        const spy = Qt.createQmlObject('import QtTest; SignalSpy { }', stage, "statusSpy")
        spy.target = errorState
        spy.signalName = "actionTriggered"
        mouseClick(errorButton, errorButton.width / 2, errorButton.height / 2)
        compare(spy.count, 1, "button must emit actionTriggered")
        spy.destroy()

        const infoState = suite.make('StatusState { severity: "info"; title: "T"; actionText: "Open" }')
        compare(findChild(infoState, "statusActionButton").variant, "primary", "info surfaces use the primary button")

        noAction.destroy()
        errorState.destroy()
        infoState.destroy()
        Theme.performanceMode = false
    }

    function test_status_state_grabs_each_replaced_state() {
        Theme.performanceMode = true
        const cases = [
            { name: "home-workshop-error", qml: 'severity: "error"; icon: "warning"; title: "Steam Workshop path not found"; message: "The application couldn\'t find your Wallpaper Engine workshop content. Please check your Steam Search Paths in Settings."; actionText: "Configure Search Paths"' },
            { name: "home-assets-warn", qml: 'severity: "warn"; title: "Wallpaper Engine Assets not found"; message: "Optional assets for some wallpapers couldn\'t be auto-detected."; actionText: "Fix Assets Path"' },
            { name: "home-empty", qml: 'severity: "info"; icon: "wallpaper"; title: "No wallpapers found matching filters."' },
            { name: "home-load-error", qml: 'severity: "error"; title: "Socket client not connected"; actionText: "Retry"' },
            { name: "steam-fallback", qml: 'severity: "warn"; title: "Steam is not running"; message: "The Workshop browser requires Steam to be running in the background to fetch wallpapers."; actionText: "Launch Steam"' },
            { name: "browse-no-items", qml: 'severity: "info"; icon: "search_off"; title: "No items found"' },
            { name: "busy", qml: 'severity: "info"; busy: true; title: "Loading wallpapers..."' }
        ]
        const hosts = []
        let pending = cases.length
        for (const testCase of cases) {
            const host = Qt.createQmlObject(
                'import QtQuick; import LwpeGui.Controls; import LwpeGui.Theme; Item { width: 800; height: 480; '
                + 'Rectangle { anchors.fill: parent; color: Theme.bgApp } '
                + 'StatusState { anchors.centerIn: parent; ' + testCase.qml + ' } }',
                stage, "grabHost")
            verify(host !== null)
            hosts.push(host)
            waitForItemPolished(host)
        }
        wait(200)
        for (let i = 0; i < cases.length; i++) {
            const fileName = cases[i].name
            hosts[i].grabToImage(function (result) {
                result.saveToFile("build/probe/status-states/" + fileName + ".png")
                pending -= 1
            })
        }
        tryVerify(() => pending === 0, 5000, "all status state grabs must finish")
        hosts.forEach(host => host.destroy())
        Theme.performanceMode = false
    }

    function test_toggle_toggles_on_click() {
        const toggle = suite.make("Toggle { }")
        toggle.x = 10
        toggle.y = 10
        compare(toggle.checked, false)
        mousePress(toggle, toggle.width / 2, toggle.height / 2)
        mouseRelease(toggle, toggle.width / 2, toggle.height / 2)
        compare(toggle.checked, true)
        mouseClick(toggle)
        compare(toggle.checked, false)
        toggle.destroy()
    }

    function test_select_selects_option() {
        const select = suite.make("Select { value: \"a\"; options: [ { value: \"a\", label: \"A\" }, { value: \"b\", label: \"B\" } ] }")
        compare(select.currentIndex, 0)
        select.popup.open()
        verify(select.popup.visible, "popup should open")
        select.activated(1)
        compare(select.value, "b")
        compare(select.currentIndex, 1)
        select.destroy()
    }

    function test_context_menu_opacity_animates_on_open_and_close() {
        Theme.performanceMode = false
        const menu = suite.make("ContextMenu { }")
        verify(menu !== null)
        verify(menu.openDuration > 0 && menu.closeDuration > 0, "menu enter/exit durations must not be 0")
        menu.show(10, 10, [{ label: "Apply" }], "Card")
        verify(menu.visible, "menu should become visible")
        let sawEnter = false
        for (let i = 0; i < 50 && menu.opacity < 1; i++) {
            wait(10)
            if (menu.opacity > 0 && menu.opacity < 1)
                sawEnter = true
        }
        verify(sawEnter, "menu opacity should pass through intermediate values on open, got " + menu.opacity)
        tryCompare(menu, "opacity", 1, 1000)
        tryVerify(() => menu.opened, 1000, "menu should finish opening")
        menu.close()
        let sawExit = false
        for (let i = 0; i < 50 && menu.opacity > 0 && menu.visible; i++) {
            wait(10)
            if (menu.opacity > 0 && menu.opacity < 1)
                sawExit = true
        }
        verify(sawExit, "menu opacity should pass through intermediate values on close, got " + menu.opacity)
        tryCompare(menu, "visible", false, 1000)
        menu.destroy()
    }

    readonly property var sortLabels: ["Trend", "Recent", "Popular", "Subscriptions", "Voted Up", "Last Updated"]

    function openSelect(labels, selectedIndex) {
        const select = suite.make("Select { x: 20; y: 20 }")
        select.options = labels.map((label, index) => ({ value: String(index), label: label }))
        select.value = String(selectedIndex)
        select.popup.open()
        verify(select.popup.visible, "popup should open")
        wait(50)
        return select
    }

    function checkIconOf(row) {
        for (const child of row.children) {
            if (child.name === "check")
                return child
        }
        return null
    }

    function test_select_popup_fits_rows() {
        const select = suite.openSelect(suite.sortLabels, 2)
        const popup = select.popup
        const list = popup.contentItem
        const contentRight = popup.width - popup.rightPadding
        console.log("[select-popup] button width " + select.width + ", popup width " + popup.width + ", content right " + contentRight + ", list width " + list.width)
        for (let i = 0; i < suite.sortLabels.length; i++) {
            const row = list.itemAtIndex(i)
            verify(row !== null, "row " + i + " should be realized")
            const check = suite.checkIconOf(row)
            verify(check !== null, "row " + i + " should have a check icon")
            const checkRight = check.mapToItem(popup.background, check.width, 0).x
            console.log("[select-popup] row " + i + " width " + row.width + " implicitWidth " + row.implicitWidth + " check right " + checkRight)
            verify(checkRight <= contentRight, "row " + i + " check right " + checkRight + " exceeds popup content right " + contentRight)
            compare(row.width, list.width, "row " + i + " should fill the popup content width")
        }
        popup.close()
        select.destroy()
    }

    function test_select_popup_elides_long_label() {
        const longLabel = "Sorted by a very long label that keeps going well past any sensible popup width ".repeat(4)
        const select = suite.openSelect([longLabel, "Short"], 0)
        select.width = 160
        const popup = select.popup
        console.log("[select-popup] long label popup width " + popup.width + ", window width " + suite.width)
        verify(popup.width <= suite.width, "popup width " + popup.width + " exceeds window width " + suite.width)
        verify(popup.width >= select.width, "popup should be at least as wide as the button")
        const row = popup.contentItem.itemAtIndex(0)
        verify(row !== null, "long row should be realized")
        const check = suite.checkIconOf(row)
        const checkRight = check.mapToItem(popup.background, check.width, 0).x
        verify(checkRight <= popup.width - popup.rightPadding, "long row check right " + checkRight + " exceeds popup content right")
        verify(row.contentItem.truncated, "long label should elide")
        popup.close()
        select.destroy()
    }

    function test_range_clamps() {
        const range = suite.make("Range { from: 0; to: 100; value: 50 }")
        range.value = 500
        compare(range.value, 100)
        range.value = -20
        compare(range.value, 0)
        range.destroy()
    }

    function test_collapse_expands() {
        const collapse = suite.make("Collapse { title: \"T\"; expanded: false }")
        compare(collapse.expanded, false)
        collapse.expanded = true
        compare(collapse.expanded, true)
        collapse.destroy()
    }

    function findText(item, text) {
        if (item.text === text)
            return item
        for (const child of item.children) {
            const found = suite.findText(child, text)
            if (found)
                return found
        }
        return null
    }

    function findWheelScroll(item) {
        if (item.wheelScale !== undefined && item.flickable !== undefined)
            return item
        const objects = item.data ? item.data : item.children
        if (!objects)
            return null
        for (const child of objects) {
            const found = suite.findWheelScroll(child)
            if (found)
                return found
        }
        return null
    }

    function test_button_sizes_to_content() {
        const button = suite.make("Button { Text { text: \"Playlist\"; font.pixelSize: 14 } }")
        waitForItemPolished(button)
        const label = button.contentItem.children[0]
        verify(button.implicitWidth > 0, "button width should come from content")
        verify(button.implicitWidth > label.implicitWidth, "button should add padding around its content")
        verify(button.implicitHeight > 0, "button height should come from content")
        button.destroy()
    }

    function test_buttons_in_row_layout_do_not_overlap() {
        const layout = Qt.createQmlObject(
            "import QtQuick; import QtQuick.Layouts; import LwpeGui.Controls; RowLayout { spacing: 8; "
            + "Button { Text { text: \"Playlist\" } } "
            + "Button { Text { text: \"Filter\" } } }", stage, "layout")
        waitForItemPolished(layout)
        const first = layout.children[0]
        const second = layout.children[1]
        verify(first.width > 0, "first button should have a width from its content")
        verify(second.x >= first.x + first.width, "second button should start after the first one ends")
        layout.destroy()
    }

    function test_select_label_fits_longest_option() {
        const select = suite.make("Select { value: \"all\"; options: [ { value: \"all\", label: \"All Levels\" }, { value: \"info\", label: \"Info\" } ] }")
        waitForItemPolished(select)
        compare(select.contentItem.truncated, false)
        select.destroy()
    }

    function test_select_width_follows_longest_label() {
        const select = suite.make("Select { value: \"a\"; options: [ { value: \"a\", label: \"Short\" }, { value: \"b\", label: \"A much longer option label for the dropdown\" } ] }")
        verify(select.implicitWidth > 200, "select should grow to fit the longest label, not stay at 200")
        select.destroy()
    }

    function test_setting_item_uses_window_width_for_wide_layout() {
        const host = Qt.createQmlObject(
            "import QtQuick; import QtQuick.Window; import LwpeGui.Controls; Window { width: 1200; height: 300; visible: true; "
            + "SettingItem { id: item; label: \"Setting\"; width: 800 } }", suite, "host")
        waitForRendering(host.contentItem)
        compare(host.contentItem.children[0].wide, true)
        host.destroy()
    }

    function test_setting_item_has_resting_shadow() {
        const item = suite.make("SettingItem { label: \"Setting\" }")
        waitForItemPolished(item)
        compare(item.layer.enabled, true)
        const component = item.layer.effect
        verify(component !== null, "shadow effect component should exist")
        const shadow = component.createObject(item)
        verify(shadow !== null, "shadow effect should instantiate")
        compare(shadow.shadowEnabled, true)
        compare(shadow.blurMax, item.restShadowBlur)
        compare(shadow.shadowVerticalOffset, item.restShadowOffset)
        compare(shadow.shadowColor, item.restShadowColor)
        shadow.destroy()
        item.destroy()
    }

    function test_setting_item_stacks_controls_vertically() {
        const item = suite.make(
            "SettingItem { width: 400; vertical: true; controls: ["
            + "Rectangle { objectName: \"firstControl\"; width: 100; height: 20 },"
            + "Rectangle { objectName: \"secondControl\"; width: 100; height: 20 } ] }")
        waitForItemPolished(item)
        const first = findChild(item, "firstControl")
        const second = findChild(item, "secondControl")
        verify(first !== null && second !== null, "controls should exist")
        compare(second.x, first.x)
        compare(second.y, first.y + first.height + item.controlGap)
        item.destroy()
    }

    function test_range_number_box_commits_on_edit() {
        const range = suite.make("Range { from: 0; to: 100; value: 10 }")
        const field = findChild(range, "rangeNumberInput")
        verify(field !== null, "number field should exist")
        field.text = "42"
        field.textEdited()
        compare(range.value, 42)
        range.destroy()
    }

    function test_app_scrollbar_defaults_to_vertical() {
        const bar = suite.make("AppScrollBar {}")
        compare(bar.orientation, Qt.Vertical)
        compare(bar.thickness, 6)
        compare(bar.contentItem.implicitWidth, 6)
        compare(bar.contentItem.color, Theme.btnPrimaryBg)
        bar.destroy()
    }

    function test_app_scrollbar_accepts_orientation_thickness_and_colors() {
        const bar = suite.make("AppScrollBar { orientation: Qt.Horizontal; thickness: 8; thumbColor: \"#111111\"; thumbHoverColor: \"#222222\" }")
        compare(bar.orientation, Qt.Horizontal)
        compare(bar.contentItem.implicitHeight, 8)
        compare(bar.contentItem.color, "#111111")
        bar.destroy()
    }

    function test_input_shows_placeholder_when_empty() {
        const input = suite.make("Input { placeholderText: \"Search workshop\" }")
        const placeholder = suite.findText(input, "Search workshop")
        verify(placeholder !== null, "placeholder text item should exist")
        compare(placeholder.visible, true)
        verify(placeholder.color.a > 0, "placeholder color should not be transparent")
        input.destroy()
    }

    function test_toast_message_uses_14px_medium() {
        const toast = suite.make("Toast { message: \"Toast message\" }")
        waitForItemPolished(toast)
        const text = suite.findText(toast, "Toast message")
        verify(text !== null, "message text should exist")
        compare(text.font.pixelSize, 14)
        compare(text.font.weight, Font.Medium)
        compare(text.lineHeightMode, Text.FixedHeight)
        compare(text.lineHeight, 20)
        toast.destroy()
    }

    function test_toast_hover_border_is_electron_value() {
        const toast = suite.make("Toast { message: \"Hover\" }")
        waitForItemPolished(toast)
        toast.x = 10
        toast.y = 10
        compare(toast.borderColor, Theme.borderColor)
        mouseMove(toast, toast.width / 2, toast.height / 2)
        verify(toast.hovered, "toast should report hover")
        compare(toast.borderColor, Qt.rgba(1, 1, 1, 0.16))
        toast.destroy()
    }

    function test_toast_progress_pauses_on_hover() {
        mouseMove(stage, 0, 0)
        const toast = suite.make("Toast { message: \"Progress\"; duration: 1000; remaining: 1000 }")
        waitForItemPolished(toast)
        tryCompare(toast, "entering", false, 2000)
        tryVerify(() => toast.progress < 1, 2000, "progress should drain while idle")
        mouseMove(toast, toast.width / 2, toast.height / 2)
        tryVerify(() => toast.hovered, 2000, "toast should be hovered")
        const held = toast.progress
        wait(150)
        compare(toast.progress, held)
        toast.destroy()
    }

    function test_toast_exit_animation_delays_removal() {
        ToastManager.clear()
        const id = ToastManager.show("bye", "success", 3000)
        const toast = suite.make("Toast { toastId: " + id + "; message: \"bye\" }")
        waitForItemPolished(toast)
        ToastManager.remove(id)
        compare(ToastManager.model.count, 1)
        verify(ToastManager.model.get(0).closing, "toast should enter its exit animation")
        wait(100)
        compare(ToastManager.model.count, 1)
        tryCompare(ToastManager.model, "count", 0, 500)
        toast.destroy()
    }

    function test_toast_two_line_message_uses_fixed_line_height() {
        const message = "A long toast message that wraps onto a second line inside the card for the spacing check"
        const toast = suite.make("Toast { message: \"" + message + "\" }")
        waitForItemPolished(toast)
        const text = findChild(toast, "messageText")
        verify(text.lineCount >= 2, "message should wrap to two lines")
        compare(text.lineHeight, 20)
        toast.destroy()
    }

    function test_toast_progress_bar_stays_inside_rounded_corners() {
        const toast = suite.make("Toast { message: \"Progress\" }")
        waitForItemPolished(toast)
        const bar = findChild(toast, "countdown")
        verify(bar.x >= toast.radius, "progress bar should start after the corner radius")
        verify(bar.x + bar.width <= toast.width - toast.radius, "progress bar should end before the right corner radius")
        toast.destroy()
    }

    function test_apply_toast_collapsed_expands_then_hides() {
        const toast = suite.make("ApplyToast {}")
        toast.show("Applied \"Wallpaper\" to DP-1", "success")
        compare(toast.shown, true)
        compare(toast.width, toast.collapsedWidth)
        const start = Date.now()
        tryCompare(toast, "expanded", true, 500)
        tryVerify(() => toast.width === toast.expandedWidth, 1000)
        verify(toast.expandedWidth <= 560, "expanded width should cap at 560")
        verify(toast.expandedWidth > toast.collapsedWidth, "expanded width should grow past the icon")
        tryCompare(toast, "expanded", false, 3000)
        tryCompare(toast, "shown", false, 3000)
        verify(Date.now() - start >= 2350, "toast should stay until about 2400 ms")
        toast.destroy()
    }

    function test_apply_toast_second_show_replaces_and_restarts() {
        const toast = suite.make("ApplyToast {}")
        toast.show("first", "success")
        wait(1500)
        toast.show("second", "error")
        wait(1200)
        verify(toast.shown, "second show should restart the hide timer")
        compare(toast.message, "second")
        compare(toast.type, "error")
        tryCompare(toast, "shown", false, 3000)
        toast.destroy()
    }

    function test_apply_toast_manager_routes_to_host() {
        const toast = suite.make("ApplyToast {}")
        ApplyToastManager.show("routed", "error")
        compare(toast.message, "routed")
        compare(toast.type, "error")
        toast.destroy()
    }

    function test_smooth_wheel_scroll_default_wheel_scale_follows_scroll_speed() {
        const handler = suite.make("SmoothWheelScroll {}")
        compare(handler.wheelScale, Theme.wheelScale)
        handler.destroy()
    }

    function test_virtual_containers_wheel_scale_follows_scroll_speed() {
        const grid = suite.make("VirtualGrid { width: 500; height: 300 }")
        const gridHandler = suite.findWheelScroll(grid)
        verify(gridHandler !== null, "VirtualGrid should contain a SmoothWheelScroll")
        compare(gridHandler.wheelScale, Theme.scrollSpeed)
        grid.destroy()

        const list = suite.make("VirtualList { width: 320; height: 300 }")
        const listHandler = suite.findWheelScroll(list)
        verify(listHandler !== null, "VirtualList should contain a SmoothWheelScroll")
        compare(listHandler.wheelScale, Theme.scrollSpeed)
        list.destroy()
    }

    function test_scroll_speed_setting_scales_wheel_notch() {
        Theme.scrollSpeed = 5
        const grid = suite.makeWheelGrid()
        const view = grid.grid
        const handler = suite.findWheelScroll(grid)
        compare(handler.wheelScale, 5)
        const start = view.contentY
        const notch = suite.notchPx()
        compare(notch, 600)
        suite.wheelNotch(grid, -120)
        for (let i = 0; i < 80 && (handler._glide.running || Math.abs(view.contentY - (start + notch)) > 3); i++)
            wait(25)
        const moved = view.contentY - start
        verify(Math.abs(moved - notch) <= 40, "scroll speed 5 should move ~" + notch + "px per notch, moved " + moved)
        grid.destroy()
    }

    function makeWheelGrid() {
        const grid = suite.make("VirtualGrid { x: 10; y: 10; width: 500; height: 300; itemWidth: 100; itemHeight: 80; gap: 10; padding: 10; model: 200; delegate: Rectangle { width: 100; height: 80 } }")
        waitForRendering(grid)
        return grid
    }

    function wheelNotch(grid, deltaY) {
        const view = grid.grid
        mouseMove(view, view.width / 2, view.height / 2)
        mouseWheel(view, view.width / 2, view.height / 2, 0, deltaY)
    }

    function waitSettled(view, handler, expected) {
        for (let i = 0; i < 80; i++) {
            if (handler && !handler._glide.running && Math.abs(view.contentY - expected) <= 3)
                return true
            if (!handler && Math.abs(view.contentY - expected) <= 3)
                return true
            wait(25)
        }
        return Math.abs(view.contentY - expected) <= 3
    }

    function test_wheel_over_cards_uses_scroll_speed() {
        const grid = suite.makeWheelGrid()
        const view = grid.grid
        const handler = suite.findWheelScroll(grid)
        const start = view.contentY
        const expected = start + suite.notchPx()
        mouseMove(view, view.width / 2, view.height / 2)
        mouseWheel(view, view.width / 2, view.height / 2, 0, -120)
        verify(suite.waitSettled(view, handler, expected), "wheel over cards should scroll scrollSpeed notches: contentY " + view.contentY + " expected " + expected)
        grid.destroy()
    }

    function test_wheel_single_notch_settles_monotonic_no_overshoot() {
        const grid = suite.makeWheelGrid()
        const view = grid.grid
        const handler = suite.findWheelScroll(grid)
        const start = view.contentY
        const expected = start + suite.notchPx()
        suite.wheelNotch(grid, -120)
        let prev = view.contentY
        let maxSeen = prev
        let monotonic = true
        for (let i = 0; i < 80 && handler._glide.running; i++) {
            wait(10)
            const y = view.contentY
            if (y < prev - 0.5)
                monotonic = false
            prev = y
            maxSeen = Math.max(maxSeen, y)
        }
        verify(suite.waitSettled(view, handler, expected), "should settle at " + expected + ", contentY " + view.contentY + " target " + handler._target)
        verify(monotonic, "single notch should move monotonically")
        verify(Math.abs(view.contentY - expected) <= 3, "settled near target, contentY " + view.contentY + " expected " + expected)
        verify(maxSeen <= expected + 5, "overshoot beyond target: max " + maxSeen + " expected " + expected)
        grid.destroy()
    }

    function test_wheel_rapid_same_direction_notches_never_backward() {
        const grid = suite.makeWheelGrid()
        const view = grid.grid
        const handler = suite.findWheelScroll(grid)
        const start = view.contentY
        const expected = start + 2 * suite.notchPx()
        suite.wheelNotch(grid, -120)
        wait(40)
        suite.wheelNotch(grid, -120)
        let prev = view.contentY
        let backward = false
        let minAfterFirst = prev
        for (let i = 0; i < 100 && handler._glide.running; i++) {
            wait(10)
            const y = view.contentY
            if (y < prev - 0.5)
                backward = true
            minAfterFirst = Math.min(minAfterFirst, y)
            prev = y
        }
        verify(suite.waitSettled(view, handler, expected), "should settle at accumulated " + expected + ", contentY " + view.contentY + " target " + handler._target)
        verify(!backward, "rapid same-direction notches moved backward, minAfterSecond " + minAfterFirst)
        verify(Math.abs(view.contentY - expected) <= 3, "settled at accumulated target, contentY " + view.contentY)
        grid.destroy()
    }

    function test_wheel_reversal_midflight_does_not_snap_back() {
        const grid = suite.makeWheelGrid()
        const view = grid.grid
        const handler = suite.findWheelScroll(grid)
        const start = view.contentY
        suite.wheelNotch(grid, -120)
        let reachedMid = false
        for (let i = 0; i < 200; i++) {
            if (view.contentY >= start + suite.notchPx() / 3) {
                reachedMid = true
                break
            }
            wait(5)
        }
        verify(reachedMid, "should reach mid-flight, contentY " + view.contentY)
        verify(view.contentY < start + suite.notchPx() * 5 / 6, "reversal should happen mid-flight, contentY " + view.contentY)
        const pre = view.contentY
        suite.wheelNotch(grid, 120)
        let prev = pre
        let minAfter = pre
        let maxStep = 0
        for (let i = 0; i < 8; i++) {
            wait(10)
            maxStep = Math.max(maxStep, Math.abs(view.contentY - prev))
            prev = view.contentY
            minAfter = Math.min(minAfter, view.contentY)
        }
        verify(minAfter >= pre - 20, "reversal snapped/teleported back within ~80ms: pre " + pre + " minAfter " + minAfter + " after " + view.contentY + " maxStep " + maxStep)
        verify(maxStep <= suite.notchPx() / 4, "jump >60px in one sampled frame after reversal: maxStep " + maxStep + " pre " + pre + " after " + view.contentY)
        verify(suite.waitSettled(view, handler, start), "should settle back at start " + start + ", contentY " + view.contentY + " target " + handler._target)
        grid.destroy()
    }
}
