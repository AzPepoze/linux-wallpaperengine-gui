import QtQuick
import QtQuick.Window
import LwpeGui.Controls
import LwpeGui.Features.Workshop
import LwpeGui.Layout
import LwpeGui.Theme

Window {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int windowWidth: 1200
    readonly property int windowHeight: 800
    readonly property int contentPadding: 10
    readonly property int toastRight: 32
    readonly property int toastBottom: 32
    readonly property int toastWidth: 420
    readonly property int toastGap: 12
    readonly property string previewGeometry: "0x0x1280x720"
    readonly property int subscribedPollInterval: 5000

    // ============================
    // State
    // ============================
    property string previewingId: ""

    signal previewToggleRequested(string folderId)

    readonly property var viewInputs: ({
        wallpapers: {
            i18n: I18n,
            settings: SettingsStore,
            wallpapers: Wallpapers,
            library: FilterModel,
            screens: ScreenModel,
            playlists: PlaylistModel,
            previewState: previewState,
            steam: SteamService,
            desktop: DesktopActions,
            themes: SidebarThemeProvider,
            markup: MarkupConverter,
            properties: WallpaperPropertyModel,
            detectedPaths: detected
        },
        workshop: {
            steam: SteamService,
            model: WorkshopModel,
            i18n: I18n,
            tagsSource: workshopTags,
            workshopFilters: WorkshopFilterModel,
            screens: ScreenModel,
            themes: SidebarThemeProvider,
            markup: MarkupConverter,
            settings: SettingsStore
        },
        logs: {
            logs: LogFilterModel,
            tr: root.tr
        },
        settings: {
            store: SettingsStore,
            i18n: I18n,
            desktop: DesktopActions,
            appVersion: Qt.application.version,
            detectedPaths: detected,
            engineOptionGroups: detected.engineOptionGroups,
            engineSettingGroups: detected.engineSettingGroups
        }
    })

    readonly property var settingsMethods: ({
        autostart: "toggle-autostart",
        restart: "restart-ui",
        openConfig: "open-config-editor"
    })
    readonly property var pathSettingKeys: ["steamPaths", "extraWallpaperDirs", "workshopDir", "wallpaperEngineDir"]
    readonly property var uiOnlySettingKeys: ["dynamicUiTheme", "dynamicSidebarTheme", "transparentUi", "uiTransparency",
                                              "enableScrollMask", "scrollSpeed", "doubleClickApply", "hideTrayLabel",
                                              "enableGridWarpAnimation", "performanceMode", "language", "autostart"]

    readonly property var filterCategories: ["tags", "typetags", "ratingtags", "resolutiontags", "categorytags",
                                             "sourcetags", "utilitytags"]
    readonly property var workshopTagParams: root.computeWorkshopTags(WorkshopFilterModel.filters, WorkshopFilterModel.defaults)
    readonly property var workshopRequiredTags: root.workshopTagParams.required
    readonly property var workshopExcludedTags: root.workshopTagParams.excluded

    QtObject {
        id: workshopTags

        property var requiredTags: root.workshopRequiredTags
        property var excludedTags: root.workshopExcludedTags
    }

    QtObject {
        id: previewState

        property string previewingId: root.previewingId
    }

    QtObject {
        id: detected

        property string wallpaperPath: ""
        property string assetsPath: ""
        property string engineImplementation: ""
        property string enginePath: ""
        readonly property bool workshopValid: detected.wallpaperPath !== ""
        readonly property bool assetsValid: detected.assetsPath !== ""
        readonly property bool engineValid: detected.enginePath !== ""
        property bool engineChecked: false
        property var engineOptionGroups: []
        property var engineSettingGroups: []
        readonly property bool engineMissing: detected.engineChecked && !detected.engineValid
    }

    // ============================
    // Helpers
    // ============================
    function tr(key, params) {
        void I18n.revision
        return I18n.t(key, params ?? {})
    }

    function computeWorkshopTags(filters, defaults) {
        const required = []
        const excluded = []
        for (let c = 0; c < root.filterCategories.length; ++c) {
            const category = root.filterCategories[c]
            const all = Object.keys((defaults && defaults[category]) || {})
            if (all.length === 0)
                continue
            const activeMap = (filters && filters[category]) || {}
            const active = all.filter(tag => activeMap[tag] === true)
            if (active.length === all.length)
                continue
            if (category === "ratingtags" || category === "typetags") {
                for (let t = 0; t < all.length; ++t) {
                    if (activeMap[all[t]] !== true)
                        excluded.push(all[t])
                }
            } else {
                for (let t = 0; t < active.length; ++t)
                    required.push(active[t])
            }
        }
        return { required: required, excluded: excluded }
    }

    function loadBackendInfo() {
        root.refreshDetectedPaths()
    }

    function refreshDetectedPaths() {
        Backend.request("get-wallpaper-base-path", null, (result, error) => {
            if (error === "")
                detected.wallpaperPath = result || ""
        })
        Backend.request("get-assets-base-path", null, (result, error) => {
            if (error === "")
                detected.assetsPath = result || ""
        })
        Backend.request("get-engine-info", null, (result, error) => {
            if (error !== "")
                return
            detected.engineImplementation = result.implementation || ""
            detected.enginePath = result.path || ""
            detected.engineChecked = true
        })
        Backend.request("get-engine-options", null, (result, error) => {
            if (error !== "") {
                ToastManager.show(Strings.t("settings.messages.engineOptionsFailed", { error: error }), "error")
                return
            }
            const groups = result.groups || []
            if (JSON.stringify(groups) !== JSON.stringify(detected.engineOptionGroups))
                detected.engineOptionGroups = groups
            const settingGroups = result.settings || []
            if (JSON.stringify(settingGroups) !== JSON.stringify(detected.engineSettingGroups))
                detected.engineSettingGroups = settingGroups
        })
    }

    function syncSteamStatus() {
        topbar.steamRunning = SteamService.available
    }

    function refreshSubscribed() {
        if (!SteamService.available) {
            FilterModel.clearSubscribedIds()
            return
        }
        steamCall.call("subscribedItems", [], (result, error) => {
            if (error)
                return
            FilterModel.setSubscribedIds(result)
        })
    }

    function refreshPreviewState() {
        Backend.request("is-preview-running", null, (result, error) => {
            if (error === "" && !(result && result.running))
                root.previewingId = ""
        })
    }

    function togglePreview(folderId) {
        if (folderId === "")
            return
        if (root.previewingId === folderId) {
            Backend.request("stop-preview", null, (result, error) => {
                if (error === "")
                    root.previewingId = ""
                root.refreshPreviewState()
            })
        } else {
            Backend.request("start-preview", { wallpaperId: folderId, geometry: root.previewGeometry }, (result, error) => {
                if (error === "")
                    root.previewingId = folderId
                root.refreshPreviewState()
            })
        }
    }

    function handleSettingsAction(action, payload) {
        const method = root.settingsMethods[action]
        if (method === undefined)
            return
        Backend.request(method, payload, (result, error) => {
            if (action === "autostart") {
                if (error === "")
                    ToastManager.show(root.tr("settings.messages.autostartToggled"), "success")
                else
                    ToastManager.show(root.tr("settings.messages.autostartFailed", { error: error }), "error")
            } else if (action === "openConfig") {
                if (error === "")
                    ToastManager.show(root.tr("settings.messages.configOpened"), "success")
                else
                    ToastManager.show(root.tr("settings.messages.configOpenFailed", { error: error }), "error")
            }
        })
    }

    // ============================
    // Main logic
    // ============================
    width: root.windowWidth
    height: root.windowHeight
    visible: true
    title: "linux-wallpaperengine-gui"
    // Qt picks the alpha channel once, when the window is created.
    color: "transparent"

    onVisibleChanged: {
        if (!root.visible) {
            Backend.notifyClosing()
            Qt.quit()
        }
    }

    onClosing: root.contentItem.forceActiveFocus()

    onPreviewToggleRequested: (folderId) => root.togglePreview(folderId)

    Binding {
        target: Theme
        property: "performanceMode"
        value: SettingsStore.performanceMode
    }

    Binding {
        target: Theme
        property: "scrollSpeed"
        value: SettingsStore.scrollSpeed
    }

    Binding {
        target: Strings
        property: "i18n"
        value: I18n
    }

    Connections {
        target: Backend

        function onConnectedChanged() {
            if (Backend.connected)
                root.loadBackendInfo()
        }

        function onBackendEvent(method, params) {
            if (method === "show-window") {
                root.show()
                root.raise()
                root.requestActivate()
            }
        }
    }

    Connections {
        target: SteamService

        function onAvailabilityChanged() {
            root.syncSteamStatus()
            root.refreshSubscribed()
        }
    }

    Connections {
        target: ScreenModel

        function onApplied(id, target) {
            Wallpapers.activeId = id;
            const title = Wallpapers.titleFor(id);
            ApplyToastManager.show(Strings.t("wallpaper.apply.applied", { title: title, target: target }), "success");
        }

        function onApplyFailed(id, target, error) {
            const title = Wallpapers.titleFor(id);
            const message = target === ""
                ? Strings.t("wallpaper.apply.noDisplay", { title: title })
                : Strings.t("wallpaper.apply.applyFailed", { title: title, error: error });
            ApplyToastManager.show(message, "error");
        }
    }

    Connections {
        target: SettingsStore

        function onValueSaved(key) {
            if (root.pathSettingKeys.indexOf(key) !== -1)
                Wallpapers.reload();
            if (root.uiOnlySettingKeys.indexOf(key) === -1)
                applyTimer.restart();
        }
    }

    Connections {
        target: Wallpapers

        function onLoadingChanged() {
            if (!Wallpapers.loading)
                root.refreshPreviewState()
        }
    }

    SteamCall {
        id: steamCall

        steam: SteamService
    }

    Timer {
        id: subscribedTimer

        interval: root.subscribedPollInterval
        repeat: true
        running: SteamService.available
        onTriggered: root.refreshSubscribed()
    }

    Timer {
        id: applyTimer

        interval: 0
        onTriggered: {
            root.refreshDetectedPaths()
            Backend.request("apply-wallpapers", null, (result, error) => {
                if (error !== "")
                    ApplyToastManager.show(Strings.t("wallpaper.apply.wallpapersFailed", { message: error }), "error")
            })
        }
    }

    ThemeSync {
        id: themeSync

        dynamicUiTheme: SettingsStore.dynamicUiTheme
        transparentUi: SettingsStore.transparentUi
        uiTransparency: SettingsStore.uiTransparency
    }

    Rectangle {
        id: surface

        property color baseColor: Qt.alpha(Theme.bgApp, 1)

        anchors.fill: parent
        color: Qt.alpha(surface.baseColor, themeSync.uiAlpha)

        Behavior on baseColor {
            EasedColorAnimation {
                duration: Theme.durationBackdrop
            }
        }

        Item {
            id: appContainer

            anchors.fill: parent

            Topbar {
                id: topbar

                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
            }

            Item {
                id: content

                anchors.top: topbar.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: root.contentPadding

                ViewSlot {
                    id: wallpapersSlot

                    anchors.fill: parent
                    view: "wallpapers"
                    inputs: root.viewInputs.wallpapers
                }
                ViewSlot {
                    anchors.fill: parent
                    view: "workshop"
                    inputs: root.viewInputs.workshop
                }
                ViewSlot {
                    anchors.fill: parent
                    view: "logs"
                    inputs: root.viewInputs.logs
                }
                ViewSlot {
                    id: settingsSlot

                    anchors.fill: parent
                    view: "settings"
                    inputs: root.viewInputs.settings
                }

                Connections {
                    target: wallpapersSlot.item

                    function onPreviewToggleRequested(folderId) {
                        root.previewToggleRequested(folderId)
                    }
                }

                Connections {
                    target: settingsSlot.item

                    function onActionRequested(action, payload) {
                        root.handleSettingsAction(action, payload)
                    }
                }

                Connections {
                    target: settingsSlot

                    function onItemChanged() {
                        if (settingsSlot.item !== null && Backend.connected)
                            SettingsStore.load()
                    }
                }
            }
        }

        ListView {
            id: toastStack

            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: root.toastRight
            anchors.bottomMargin: root.toastBottom
            width: root.toastWidth
            height: contentHeight
            spacing: root.toastGap
            interactive: false
            verticalLayoutDirection: ListView.BottomToTop
            model: ToastManager.model

            displaced: Transition {
                NumberAnimation {
                    properties: "y"
                    duration: Theme.duration(300)
                    easing.type: Easing.OutCubic
                }
            }

            delegate: Item {
                id: entry

                required property int toastId
                required property string message
                required property string type
                required property int duration
                required property int remaining
                required property bool paused

                width: toast.width
                height: toast.height

                Toast {
                    id: toast

                    toastId: entry.toastId
                    message: entry.message
                    type: entry.type
                    duration: entry.duration
                    remaining: entry.remaining
                    paused: entry.paused
                    backdropSource: appContainer
                }
            }
        }

        ApplyToast {
            id: applyToast
        }

        ContextMenu {
            id: contextMenu
        }
    }

    Component.onCompleted: {
        Overlays.contextMenu = contextMenu
        if (Backend.initialView !== "")
            Navigation.setView(Backend.initialView)
        root.syncSteamStatus()
        root.refreshSubscribed()
        if (Backend.connected)
            root.loadBackendInfo()
    }
}
