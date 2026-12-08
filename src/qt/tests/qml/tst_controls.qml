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
}
