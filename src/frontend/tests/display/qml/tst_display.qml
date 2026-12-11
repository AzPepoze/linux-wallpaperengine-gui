import QtQuick
import QtTest
import LwpeGui.Features.Display

TestCase {
    id: suite

    name: "Display"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    Item {
        id: stage

        anchors.fill: parent
    }

    function make(qml) {
        return Qt.createQmlObject("import QtQuick; import LwpeGui.Features.Display; " + qml, stage, "dyn")
    }

    function answerScreens() {
        ctxScreens.refresh()
        const screens = ctxProbe.expect("get-screens")
        verify(screens.method === "get-screens")
        ctxProbe.reply(screens, {success: true, screens: ["DP-1", "HDMI-1"]})
        const config = ctxProbe.expect("get-config")
        verify(config.method === "get-config")
        ctxProbe.reply(config, {
            success: true,
            cloneMode: false,
            spanMode: false,
            screens: [{name: "DP-1", wallpaper: "local-alpha"}]
        })
        tryCompare(ctxScreens, "count", 2)
    }

    function test_clone_toggle_sends_toggle_clone_mode() {
        const bar = suite.make('DisplayBar { i18n: ctxI18n; screens: ctxScreens; wallpaperId: "local-alpha" }')
        verify(bar !== null)
        bar.setMode("clone")
        const request = ctxProbe.expect("toggle-clone-mode")
        compare(request.method, "toggle-clone-mode")
        compare(request.params.enabled, true)
        compare(request.params.globalWallpaper, "local-alpha")
        bar.destroy()
    }

    function test_assign_to_second_screen_sends_set_wallpaper() {
        suite.answerScreens()
        const manager = suite.make('DisplayManager { i18n: ctxI18n; screens: ctxScreens; wallpapers: ctxWallpapers }')
        verify(manager !== null)
        compare(manager.unifiedId(), "local-alpha")
        manager.selectScreen("HDMI-1", "")
        compare(ctxScreens.selectedScreen, "HDMI-1")
        ctxScreens.apply("local-gamma")
        const request = ctxProbe.expect("set-wallpaper")
        compare(request.method, "set-wallpaper")
        compare(request.params.id, "local-gamma")
        compare(request.params.screen, "HDMI-1")
        manager.destroy()
    }

    function test_screen_preview_placeholder_when_empty() {
        const preview = suite.make('ScreenPreview { src: ""; placeholder: "No Wallpaper" }')
        compare(preview.width, 150)
        compare(preview.height, 150)
        preview.destroy()
    }
}
