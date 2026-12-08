import QtQuick
import QtTest
import Wpe.Controls
import Wpe.Features.Settings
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
            'import Wpe.Features.Settings; ExecutableSettings { settings: settingsState; tr: suite.tr; detectedPaths: ({ wallpaperPath: "", assetsPath: "", workshopValid: false, assetsValid: false }); desktop: fakeDesktop }',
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
            'import Wpe.Features.Settings; ToggleSetting { settings: settingsState; settingKey: "dynamicUiTheme"; label: "x" }',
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
            'import Wpe.Features.Settings; GeneralSettings { settings: settingsState; tr: suite.tr; i18n: fakeI18n }',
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
            'import Wpe.Features.Settings; GeneralSettings { settings: settingsState; tr: suite.tr; i18n: fakeI18n }',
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
        verify(range.visible, "range control should be visible")
        const slider = range.children[0]
        const box = field.parent
        verify(slider.width > 0, "slider should have a width, got " + slider.width)
        verify(box.x >= 0 && box.x + box.width <= range.width, "number box should sit inside the range")
        general.destroy()
    }

    function test_scroll_mask_follows_setting() {
        fakeStore.stored = ({ enableScrollMask: false })
        fakeStore.loaded()
        const fade = findChild(shell, "scrollFadeMask")
        verify(fade !== null, "scroll fade mask should exist")
        verify(fade.source !== null, "mask should target the scroller")
        compare(fade.maskEnabled, false)
        compare(fade.source.layer.enabled, false)
        fakeStore.stored = ({ enableScrollMask: true })
        fakeStore.loaded()
        compare(fade.maskEnabled, true)
        compare(fade.source.layer.enabled, true)
    }

    function test_range_setting_keeps_fractional_steps() {
        fakeStore.setCalls = []
        const setting = Qt.createQmlObject(
            'import Wpe.Features.Settings; RangeSetting { settings: settingsState; settingKey: "rangeProbe"; from: 0; to: 1; stepSize: 0.1 }',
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
}
