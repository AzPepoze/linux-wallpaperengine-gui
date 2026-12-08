import QtQuick
import QtQuick.Window
import Wpe.Controls
import Wpe.Layout
import Wpe.Theme

Window {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int windowWidth: 1200
    readonly property int windowHeight: 800
    readonly property int contentPadding: 10
    readonly property int topbarSlideOffset: -40
    readonly property int contentSlideOffset: 30
    readonly property int fadeMs: 600
    readonly property int topbarSlideMs: 800
    readonly property int topbarDelayMs: 150
    readonly property int contentSlideMs: 800
    readonly property int contentDelayMs: 350
    readonly property int toastRight: 32
    readonly property int toastBottom: 32
    readonly property int toastWidth: 420
    readonly property int toastGap: 12
    readonly property string previewGeometry: "0x0x1280x720"

    // ============================
    // State
    // ============================
    property var startupProblems: []
    property string previewingId: ""

    signal previewToggleRequested(string folderId)

    readonly property var viewInputs: ({
        wallpapers: {
            i18n: I18n,
            settings: SettingsStore,
            wallpapers: Wallpapers,
            library: FilterModel,
            screens: ScreenModel,
            playlists: PlaylistModel
        },
        workshop: {
            steam: SteamService,
            model: WorkshopModel,
            i18n: I18n,
            tagsSource: workshopTags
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
            detectedPaths: detected
        }
    })

    readonly property var settingsMethods: ({
        autostart: "toggle-autostart",
        restart: "restart-ui",
        openConfig: "open-config-editor"
    })

    readonly property var filterCategories: ["tags", "typetags", "ratingtags", "resolutiontags", "categorytags",
                                             "sourcetags", "utilitytags"]
    readonly property var workshopTagParams: root.computeWorkshopTags(FilterModel.filters, FilterModel.defaults)
    readonly property var workshopRequiredTags: root.workshopTagParams.required
    readonly property var workshopExcludedTags: root.workshopTagParams.excluded

    QtObject {
        id: workshopTags

        property var requiredTags: root.workshopRequiredTags
        property var excludedTags: root.workshopExcludedTags
    }

    QtObject {
        id: detected

        property string wallpaperPath: ""
        property string assetsPath: ""
        readonly property bool workshopValid: detected.wallpaperPath !== ""
        readonly property bool assetsValid: detected.assetsPath !== ""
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

    function requestStartupProblems() {
        Backend.request("get-startup-problems", null, (result, error) => {
            if (error === "")
                root.startupProblems = result
        })
    }

    function loadBackendInfo() {
        root.requestStartupProblems()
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
    }

    function syncSteamStatus() {
        topbar.steamRunning = SteamService.available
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
        if (action === "openPath") {
            DesktopActions.openPath(payload)
            return
        }
        const method = root.settingsMethods[action]
        if (method !== undefined)
            Backend.request(method, payload, null)
    }

    // ============================
    // Main logic
    // ============================
    width: root.windowWidth
    height: root.windowHeight
    visible: true
    title: "linux-wallpaperengine-gui"
    color: SettingsStore.transparentUi ? "transparent" : Theme.bgApp

    onVisibleChanged: {
        if (!root.visible)
            Qt.quit()
    }

    onPreviewToggleRequested: (folderId) => root.togglePreview(folderId)

    onStartupProblemsChanged: {
        if (root.startupProblems.length > 0)
            problemsDialog.open()
    }

    Binding {
        target: Theme
        property: "performanceMode"
        value: SettingsStore.performanceMode
    }

    Connections {
        target: Backend

        function onConnectedChanged() {
            if (Backend.connected)
                root.loadBackendInfo()
        }
    }

    Connections {
        target: SteamService

        function onAvailabilityChanged() {
            root.syncSteamStatus()
        }
    }

    Connections {
        target: SettingsStore

        function onValueChanged() {
            applyTimer.restart()
        }
    }

    Connections {
        target: Wallpapers

        function onLoadingChanged() {
            if (!Wallpapers.loading)
                root.refreshPreviewState()
        }
    }

    Timer {
        id: applyTimer

        interval: 0
        onTriggered: {
            root.refreshDetectedPaths()
            Backend.request("apply-wallpapers", null, null)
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

        anchors.fill: parent
        color: Theme.bgApp

        Item {
            id: appContainer

            anchors.fill: parent
            opacity: 0

            NumberAnimation on opacity {
                running: true
                from: 0
                to: 1
                duration: Theme.duration(root.fadeMs)
            }

            Topbar {
                id: topbar

                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                transform: Translate { id: topbarShift; y: root.topbarSlideOffset }

                SequentialAnimation {
                    running: true
                    PauseAnimation { duration: Theme.duration(root.topbarDelayMs) }
                    NumberAnimation {
                        target: topbarShift
                        property: "y"
                        from: root.topbarSlideOffset
                        to: 0
                        duration: Theme.duration(root.topbarSlideMs)
                        easing.type: Easing.OutBack
                    }
                }
            }

            Item {
                id: content

                anchors.top: topbar.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: root.contentPadding
                transform: Translate { id: contentShift; y: root.contentSlideOffset }

                SequentialAnimation {
                    running: true
                    PauseAnimation { duration: Theme.duration(root.contentDelayMs) }
                    NumberAnimation {
                        target: contentShift
                        property: "y"
                        from: root.contentSlideOffset
                        to: 0
                        duration: Theme.duration(root.contentSlideMs)
                        easing.type: Easing.OutCubic
                    }
                }

                ViewSlot {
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
                }
            }
        }

        ApplyNotice {
            id: applyNotice
        }

        ContextMenu {
            id: contextMenu
        }

        ProblemsDialog {
            id: problemsDialog

            problems: root.startupProblems
        }
    }

    Component.onCompleted: {
        Overlays.contextMenu = contextMenu
        Overlays.applyNotice = applyNotice
        root.syncSteamStatus()
        if (Backend.connected)
            root.loadBackendInfo()
    }
}
