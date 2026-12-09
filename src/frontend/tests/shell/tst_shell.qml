import QtQuick
import QtTest
import QtCore
import Wpe.Layout
import Wpe.Theme

TestCase {
    id: suite

    name: "AppShell"
    width: 1200
    height: 800
    when: windowShown
    visible: true

    readonly property string redSource: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAEUlEQVR4nGP4z8AARwgWXg4ArpMP8aaUSCMAAAAASUVORK5CYII="
    readonly property string blueSource: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAEElEQVR4nGNgYPiPhIjiAACOsw/xs6MvMwAAAABJRU5ErkJggg=="
    readonly property var fakeProblems: [
        { kind: "qt", message: "Qt 6 not found", hint: "Install Qt 6.5 or newer." },
        { kind: "engine", message: "linux-wallpaperengine not found (looked in: PATH)", hint: "" }
    ]

    function init() {
        Navigation.setView("wallpapers")
        Navigation.sidebarHidden = true
        Navigation.sidebarWidth = Navigation.defaultSidebarWidth
        Navigation.filterPanelWidth = Navigation.defaultFilterPanelWidth
    }

    function test_navigationSwitching() {
        compare(Navigation.activeView, "wallpapers")
        Navigation.setView("logs")
        compare(Navigation.activeView, "logs")
        Navigation.setView("unknown-view")
        compare(Navigation.activeView, "logs")
        verify(Navigation.isView("settings"))
        verify(!Navigation.isView("unknown-view"))
    }

    function test_viewSourceUrls() {
        compare(Navigation.viewSource("wallpapers"), "../Features/Home/HomeView.qml")
        compare(Navigation.viewSource("workshop"), "../Features/Workshop/WorkshopView.qml")
        compare(Navigation.viewSource("logs"), "../Features/Logs/LogsView.qml")
        compare(Navigation.viewSource("settings"), "../Features/Settings/SettingsView.qml")
        compare(Navigation.titleKey("wallpapers"), "topbar.home")
        compare(Navigation.titleKey("workshop"), "topbar.workshop")
        compare(Navigation.titleKey("logs"), "topbar.logs")
        compare(Navigation.titleKey("settings"), "topbar.settings")
    }

    function test_sidebarStateDefaults() {
        compare(Navigation.sidebarHidden, true)
        compare(Navigation.sidebarWidth, 350)
        compare(Navigation.filterPanelWidth, 300)
    }

    function test_widthsPersistThroughSettings() {
        Navigation.sidebarWidth = 480
        Navigation.filterPanelWidth = 260
        const reader = Qt.createQmlObject(
            'import QtCore; Settings { category: "Navigation"; property int sidebarWidth: 0; property int filterPanelWidth: 0 }',
            suite, "reader")
        compare(reader.sidebarWidth, 480)
        compare(reader.filterPanelWidth, 260)
        reader.destroy()
    }

    function test_onlyActiveViewIsLoaded() {
        const logs = Qt.createQmlObject(
            'import Wpe.Layout; ViewSlot { width: 100; height: 100; view: "logs" }', suite, "logsSlot")
        const loader = logs.children[0]
        compare(loader.active, false)
        compare(loader.item, null)
        Navigation.setView("logs")
        tryCompare(loader, "active", true)
        verify(loader.status === Loader.Error || loader.item !== null)
        logs.destroy()
    }

    function test_failedViewShowsStatusState() {
        Navigation.setView("workshop")
        const slot = Qt.createQmlObject(
            'import Wpe.Layout; ViewSlot { width: 100; height: 100; view: "workshop" }', suite, "workshopSlot")
        const loader = slot.children[0]
        tryVerify(function () { return loader.status === Loader.Error || loader.status === Loader.Ready }, 2000)
        compare(slot.failed, loader.status === Loader.Error)
        slot.destroy()
    }

    function test_problemsDialogShowsGivenList() {
        const dialog = Qt.createQmlObject('import Wpe.Layout; ProblemsDialog {}', suite, "problems")
        dialog.problems = fakeProblems
        compare(dialog.messages.length, 2)
        compare(dialog.messages[0], "Qt 6 not found")
        compare(dialog.messages[1], "linux-wallpaperengine not found (looked in: PATH)")
        dialog.open()
        tryCompare(dialog, "visible", true)
        dialog.close()
        dialog.destroy()
    }

    function test_topbarIndicatorFollowsActiveView() {
        const topbar = Qt.createQmlObject('import Wpe.Layout; Topbar { width: 1000; height: 60 }', suite, "topbar")
        compare(topbar.selectedIndex, 0)
        Navigation.setView("logs")
        compare(topbar.selectedIndex, 2)
        topbar.destroy()
    }

    function test_appBackgroundCrossfades() {
        Theme.performanceMode = false
        const bg = Qt.createQmlObject('import Wpe.Layout; AppBackground { width: 200; height: 100 }', suite, "appBackground")
        const under = findChild(bg, "appBackgroundUnder")
        const over = findChild(bg, "appBackgroundOver")
        verify(under !== null && over !== null)
        compare(over.opacity, 0)

        bg.source = suite.redSource
        tryVerify(function () {
            return String(under.source) === suite.redSource && under.opacity === 1 && over.opacity === 0
        }, 5000)

        bg.source = suite.blueSource
        let sawMid = false
        let guard = 0
        while (guard < 100) {
            wait(50)
            guard++
            verify(under.opacity > 0 || over.opacity > 0)
            if (under.opacity > 0 && under.opacity < 1 && over.opacity > 0 && over.opacity < 1)
                sawMid = true
            if (String(under.source) === suite.blueSource && under.opacity === 1 && over.opacity === 0)
                break
        }
        verify(sawMid)
        compare(String(under.source), suite.blueSource)
        compare(under.opacity, 1)
        compare(over.opacity, 0)
        bg.destroy()
    }

    function test_layoutComponentsInstantiate() {
        const components = [
            'import Wpe.Layout; Toolbar { title: "t"; showRefresh: true }',
            'import Wpe.Layout; SidebarShell { hasContent: true }',
            'import Wpe.Layout; AppBackground { width: 100; height: 100 }',
            'import Wpe.Layout; SidebarEmpty {}',
            'import Wpe.Layout; Topbar {}'
        ]
        for (let i = 0; i < components.length; ++i) {
            const item = Qt.createQmlObject(components[i], suite, "component" + i)
            verify(item !== null)
            item.destroy()
        }
    }
}
