import QtQuick
import QtTest
import LwpeGui.Controls
import LwpeGui.Features.Settings
import LwpeGui.Theme
import "../../qml/Features/Settings/SettingsSchema.js" as Schema

TestCase {
    id: suite

    name: "Settings"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    QtObject {
        id: fakeStore

        property var stored: ({})
        property var setCalls: []

        signal loaded()
        signal valueChanged(string key, var value)
        signal saveFailed(string key, string reason)

        function value(key) {
            return stored[key]
        }

        function setValue(key, value) {
            setCalls = setCalls.concat([{ key: key, value: value }])
            valueChanged(key, value)
        }

        function lastCall() {
            return setCalls[setCalls.length - 1]
        }
    }

    QtObject {
        id: fakeI18n

        property string language: "en"
        property int revision: 0

        function t(key) {
            return key
        }
    }

    QtObject {
        id: fakeDesktop

        property var openedUrls: []
        property bool existsResult: true

        function openUrl(url) {
            openedUrls = openedUrls.concat([url])
            return true
        }

        function fileExists(path) {
            return existsResult
        }
    }

    QtObject {
        id: unloadedStore

        property var stored: ({})

        signal loaded()
        signal valueChanged(string key, var value)
        signal saveFailed(string key, string reason)

        function value(key) {
            return stored[key]
        }

        function setValue(key, value) {}
    }

    SettingsState {
        id: settingsState

        store: fakeStore
    }

    Binding {
        target: Theme
        property: "scrollSpeed"
        value: settingsState.value(Schema.keys.scrollSpeed)
    }

    function tr(key) {
        return fakeI18n.t(key)
    }

    Settings {
        id: shell

        width: 1200
        height: 800
        store: fakeStore
        i18n: fakeI18n
        tr: suite.tr
        desktop: fakeDesktop
    }

    Settings {
        id: unloadedShell

        visible: false
        width: 1200
        height: 800
        store: unloadedStore
        i18n: fakeI18n
        tr: suite.tr
        desktop: fakeDesktop
    }

    function test_sections_wait_for_load() {
        compare(unloadedShell.sectionItems.length, 0)
    }

    function test_executable_missing_binary_prompts_without_saving() {
        fakeDesktop.existsResult = false
        settingsState.put(Schema.keys.binaryLocation, "/before")
        const executable = Qt.createQmlObject(
            'import LwpeGui.Features.Settings; ExecutableSettings { settings: settingsState; tr: suite.tr; detectedPaths: ({ wallpaperPath: "", assetsPath: "", workshopValid: false, assetsValid: false }); desktop: fakeDesktop }',
            suite, "executableMissing")
        executable.chooseBinary("/missing/linux-wallpaperengine")
        const dialog = findChild(executable, "missingDialog")
        verify(dialog !== null, "missing-file dialog should exist")
        tryCompare(dialog, "visible", true)
        compare(settingsState.value(Schema.keys.binaryLocation), "/before")
        dialog.accepted()
        compare(settingsState.value(Schema.keys.binaryLocation), "")
        settingsState.pending = ({})
        dialog.close()
        executable.destroy()
        fakeDesktop.existsResult = true
    }

    function test_save_failure_shows_error_toast() {
        ToastManager.clear()
        const before = ToastManager.model.count
        fakeStore.saveFailed(Schema.keys.fps, "backend offline")
        verify(ToastManager.model.count > before)
        const toast = ToastManager.model.get(0)
        compare(toast.type, "error")
        compare(toast.message, "Error saving settings: backend offline")
        ToastManager.clear()
    }

    function test_shell_has_all_sections() {
        fakeStore.loaded()
        compare(shell.sectionItems.length, 7)
        for (const id of ["general", "engine", "audio", "interaction", "executable", "advanced", "about"]) {
            verify(shell.sectionById(id) !== undefined, id + " section should exist")
        }
    }

    function test_sections_instantiate_offscreen() {
        fakeStore.loaded()
        wait(600)
        for (const section of shell.sectionItems) {
            verify(section.height > 0, section.sectionId + " should lay out")
        }
    }

    function test_toggle_saves_key_and_value() {
        const toggle = Qt.createQmlObject(
            'import LwpeGui.Features.Settings; ToggleSetting { settings: settingsState; settingKey: "dynamicUiTheme"; label: "x" }',
            suite, "toggle")
        const control = findChild(toggle, "settingControl")
        verify(control !== null, "toggle control should exist")
        mouseClick(control)
        compare(control.checked, true)
        wait(Schema.saveDelayMs + 200)
        compare(fakeStore.lastCall().key, "dynamicUiTheme")
        compare(fakeStore.lastCall().value, true)
        toggle.destroy()
    }

    function test_language_change_updates_i18n_and_saves() {
        const general = Qt.createQmlObject(
            'import LwpeGui.Features.Settings; GeneralSettings { settings: settingsState; tr: suite.tr; i18n: fakeI18n }',
            suite, "general")
        const select = findChild(general, "languageSelect")
        verify(select !== null, "language select should exist")
        select.popup.open()
        select.activated(1)
        compare(fakeI18n.language, "ru")
        wait(Schema.saveDelayMs + 200)
        compare(fakeStore.lastCall().key, "language")
        compare(fakeStore.lastCall().value, "ru")
        general.destroy()
    }

    function test_store_load_refreshes_values() {
        fakeStore.stored = ({ "FPS": 60 })
        fakeStore.loaded()
        compare(settingsState.value("FPS"), 60)
        compare(settingsState.value("layer"), "bottom")
        compare(settingsState.value("language"), "en")
    }

    function test_range_setting_control_has_width() {
        fakeStore.stored = ({ "transparentUi": true })
        fakeStore.loaded()
        const general = Qt.createQmlObject(
            'import LwpeGui.Features.Settings; GeneralSettings { settings: settingsState; tr: suite.tr; i18n: fakeI18n }',
            suite, "transparencySetting")
        general.width = 1000
        wait(700)
        const field = findChild(general, "rangeNumberInput")
        verify(field !== null, "transparency range should exist")
        let range = field
        while (range !== null && range.objectName !== "settingControl")
            range = range.parent
        verify(range !== null, "transparency row should hold a range control")
        verify(range.width >= range.minWidth, "range control should get a width, got " + range.width)
        compare(range.width, 209)
        verify(range.visible, "range control should be visible")
        const slider = range.children[0]
        const box = field.parent
        verify(slider.width > 0, "slider should have a width, got " + slider.width)
        compare(slider.width, 129)
        verify(box.x >= 0 && box.x + box.width <= range.width, "number box should sit inside the range")
        general.destroy()
    }

    function test_range_setting_keeps_fractional_steps() {
        fakeStore.setCalls = []
        const setting = Qt.createQmlObject(
            'import LwpeGui.Features.Settings; RangeSetting { settings: settingsState; settingKey: "rangeProbe"; from: 0; to: 1; stepSize: 0.1 }',
            suite, "rangeSetting")
        const control = findChild(setting, "settingControl")
        verify(control !== null, "range control should exist")
        control.value = 0.3
        compare(settingsState.value("rangeProbe"), 0.3)
        wait(Schema.saveDelayMs + 200)
        const calls = fakeStore.setCalls.filter(call => call.key === "rangeProbe")
        compare(calls.length, 1)
        compare(calls[0].value, 0.3)
        setting.destroy()
    }

    function wheelHandler(item) {
        if (item.wheelScale !== undefined && item.flickable !== undefined)
            return item
        const objects = item.data ? item.data : item.children
        if (!objects)
            return null
        for (const child of objects) {
            const found = suite.wheelHandler(child)
            if (found)
                return found
        }
        return null
    }

    function makeScrollGrid() {
        const grid = Qt.createQmlObject(
            'import QtQuick; import LwpeGui.Controls; VirtualGrid { x: 10; y: 10; width: 500; height: 300; itemWidth: 100; itemHeight: 80; gap: 10; padding: 10; model: 200; delegate: Rectangle { width: 100; height: 80 } }',
            suite, "scrollGrid")
        waitForRendering(grid)
        return grid
    }

    function settleWheel(handler) {
        for (let i = 0; i < 80 && handler._glide.running; i++)
            wait(25)
    }

    function wheelMovePx(grid, angleY, pixelY) {
        const handler = suite.wheelHandler(grid)
        const view = grid.grid
        const start = view.contentY
        if (pixelY === 0) {
            mouseMove(view, view.width / 2, view.height / 2)
            mouseWheel(view, view.width / 2, view.height / 2, 0, angleY)
        } else {
            // Shape logged from a real Wayland mouse: phase none, and the seat reports the device as a touchpad.
            handler.handleWheel({ angleDelta: { x: 0, y: angleY }, pixelDelta: { x: 0, y: pixelY }, phase: Qt.NoScrollPhase, device: { type: InputDevice.TouchPad }, accepted: false })
        }
        suite.settleWheel(handler)
        return view.contentY - start
    }

    function test_scroll_speed_setting_scales_home_wheel_distance() {
        const grid = suite.makeScrollGrid()
        const slowSpeed = Schema.defaults.scrollSpeed
        const fastSpeed = 2
        const notch = 120
        const pixelPerNotch = 40

        compare(Theme.scrollSpeed, slowSpeed)
        const slowAngle = suite.wheelMovePx(grid, -notch, 0)
        const slowPixel = suite.wheelMovePx(grid, -notch, -pixelPerNotch)

        settingsState.set(Schema.keys.scrollSpeed, fastSpeed)
        compare(Theme.scrollSpeed, fastSpeed)
        wait(Schema.saveDelayMs + 200)
        const calls = fakeStore.setCalls.filter(call => call.key === Schema.keys.scrollSpeed)
        compare(calls[calls.length - 1].value, fastSpeed)

        const fastAngle = suite.wheelMovePx(grid, -notch, 0)
        const fastPixel = suite.wheelMovePx(grid, -notch, -pixelPerNotch)
        const ratio = fastSpeed / slowSpeed
        const tolerance = 40
        verify(Math.abs(fastAngle - slowAngle * ratio) <= tolerance,
            "angleDelta-only notch should scale " + ratio + "x: slow " + slowAngle + " fast " + fastAngle)
        verify(Math.abs(fastPixel - slowPixel * ratio) <= tolerance,
            "angleDelta+pixelDelta mouse notch should scale " + ratio + "x: slow " + slowPixel + " fast " + fastPixel)

        grid.destroy()
        settingsState.set(Schema.keys.scrollSpeed, slowSpeed)
        wait(Schema.saveDelayMs + 200)
    }
}
