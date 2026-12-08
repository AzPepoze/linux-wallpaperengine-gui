import QtQuick
import QtTest
import Wpe.Controls
import Wpe.Theme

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
        "EmptyState", "Refresh", "Collapse", "ContextMenu", "Toast", "ApplyNotice",
        "ListEditor", "PathListEditor", "ColorPicker", "CopyableCode", "Browse",
        "VirtualGrid", "VirtualList", "SmoothWheelScroll", "AppScrollBar", "EdgeFadeMask"
    ]

    Item {
        id: stage

        anchors.fill: parent
        visible: true
    }

    function make(qml) {
        return Qt.createQmlObject("import QtQuick; import Wpe.Controls; " + qml, stage, "dyn")
    }

    function test_defaults_instantiate() {
        for (const name of suite.controlNames) {
            const item = suite.make(name + " {}")
            verify(item !== null, name + " should instantiate with defaults")
            item.destroy()
        }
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
            "import QtQuick; import QtQuick.Layouts; import Wpe.Controls; RowLayout { spacing: 8; "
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
            "import QtQuick; import QtQuick.Window; import Wpe.Controls; Window { width: 1200; height: 300; visible: true; "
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

    function test_tmp_mask_diag() {
        const host = Qt.createQmlObject(
            "import QtQuick; import QtQuick.Effects; Item { width: 100; height: 100; "
            + "Rectangle { objectName: \"src\"; width: 100; height: 100; color: \"red\"; "
            + "layer.enabled: true; layer.effect: MultiEffect { maskEnabled: true; maskSource: m } } "
            + "ShaderEffectSource { id: m; width: 0; height: 0; textureSize: Qt.size(100, 100); "
            + "sourceItem: maskContent; hideSource: true; live: true } "
            + "Item { id: maskContent; width: 100; height: 100; "
            + "Rectangle { anchors.fill: parent; gradient: Gradient { "
            + "GradientStop { position: 0; color: \"transparent\" } "
            + "GradientStop { position: 0.5; color: \"white\" } "
            + "GradientStop { position: 1; color: \"white\" } } } } }", stage, "diag")
        waitForRendering(host)
        wait(100)
        host.grabToImage(function (result) { result.saveToFile("/tmp/diag.png") })
        wait(500)
    }

    function test_edge_fade_mask_layers_source() {
        const host = Qt.createQmlObject(
            "import QtQuick; import Wpe.Controls; Item { width: 200; height: 100; "
            + "Rectangle { objectName: \"fadeSource\"; id: src; anchors.fill: parent } "
            + "EdgeFadeMask { objectName: \"fadeMask\"; id: fade; source: src; anchors.fill: src } }", stage, "edgeFade")
        const src = findChild(host, "fadeSource")
        const fade = findChild(host, "fadeMask")
        verify(fade.fadeColor === undefined, "mask must not paint a fade color")
        compare(fade.maskEnabled, true)
        compare(src.layer.enabled, true)
        fade.maskEnabled = false
        compare(src.layer.enabled, false)
        fade.maskEnabled = true
        compare(src.layer.enabled, true)
        host.destroy()
    }

    function test_input_shows_placeholder_when_empty() {
        const input = suite.make("Input { placeholderText: \"Search workshop\" }")
        const placeholder = suite.findText(input, "Search workshop")
        verify(placeholder !== null, "placeholder text item should exist")
        compare(placeholder.visible, true)
        verify(placeholder.color.a > 0, "placeholder color should not be transparent")
        input.destroy()
    }
}
