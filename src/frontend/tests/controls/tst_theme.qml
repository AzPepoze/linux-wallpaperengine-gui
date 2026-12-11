import QtQuick
import QtTest
import LwpeGui.Controls
import LwpeGui.Theme

TestCase {
    id: suite

    name: "ThemeAndLayout"
    width: 800
    height: 600
    when: windowShown
    visible: true

    Item {
        id: stage

        anchors.fill: parent
        visible: true
    }

    function make(qml) {
        return Qt.createQmlObject("import QtQuick; import LwpeGui.Controls; " + qml, stage, "dyn")
    }

    function init() {
        Theme.performanceMode = false
        Theme.resetOverrides()
    }

    function test_performance_mode_zeroes_durations() {
        compare(Theme.durationBase, 200)
        compare(Theme.durationSlow, 300)
        compare(Theme.durationBackdrop, 800)
        Theme.performanceMode = true
        compare(Theme.durationBase, 0)
        compare(Theme.durationSlow, 0)
        compare(Theme.durationBackdrop, 0)
        compare(Theme.duration(250), 0)
        Theme.performanceMode = false
        compare(Theme.durationBase, 200)
        compare(Theme.durationBackdrop, 800)
    }

    function test_apply_and_reset_overrides() {
        Theme.applyOverrides({ "--bg-app": Qt.color("#ff0000") })
        compare(Theme.bgApp, Qt.color("#ff0000"))
        Theme.resetOverrides()
        compare(Theme.bgApp, Qt.rgba(29 / 255, 29 / 255, 29 / 255, 1))
    }

    function test_color_override_changes_bg_app() {
        Theme.applyOverrides({ "--bg-app": Qt.rgba(0, 1, 0, 1) })
        compare(Theme.bgApp, Qt.rgba(0, 1, 0, 1))
    }

    function test_string_override_is_ignored() {
        const before = Theme.bgApp
        Theme.applyOverrides({ "--bg-app": "rgba(0, 255, 0, 1)" })
        compare(Theme.bgApp, before)
        verify(Theme.bgApp !== Qt.color("#000000"))
    }

    function test_toast_queue_newest_first_and_expires() {
        ToastManager.clear()
        const first = ToastManager.show("one", "success", 200)
        const second = ToastManager.show("two", "error", 400)
        compare(ToastManager.model.count, 2)
        compare(ToastManager.model.get(0).toastId, second)
        ToastManager.tick(200)
        compare(ToastManager.model.count, 2)
        verify(ToastManager.model.get(1).closing)
        ToastManager.finish(first)
        compare(ToastManager.model.count, 1)
        compare(ToastManager.model.get(0).toastId, second)
        ToastManager.tick(200)
        verify(ToastManager.model.get(0).closing)
        ToastManager.finish(second)
        compare(ToastManager.model.count, 0)
        verify(first !== second)
    }

    function test_toast_paused_does_not_expire() {
        ToastManager.clear()
        const id = ToastManager.show("hold", "info", 100)
        ToastManager.setPaused(id, true)
        ToastManager.tick(1000)
        compare(ToastManager.model.count, 1)
        compare(ToastManager.model.get(0).closing, false)
        ToastManager.setPaused(id, false)
        ToastManager.tick(100)
        verify(ToastManager.model.get(0).closing)
        ToastManager.finish(id)
        compare(ToastManager.model.count, 0)
    }

    function test_virtual_grid_columns_formula() {
        const grid = make("VirtualGrid { width: 500; height: 300; itemWidth: 100; itemHeight: 80; gap: 10; padding: 10; model: 10; delegate: Rectangle { width: 100; height: 80 } }")
        compare(grid.columns, Math.floor((500 - 2 * 10 + 10) / (100 + 10)))
        compare(grid.columns, 4)
        grid.width = 230
        compare(grid.columns, 2)
        grid.destroy()
    }
}
