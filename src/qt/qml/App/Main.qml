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

    // ============================
    // State
    // ============================
    property var startupProblems: []

    // ============================
    // Helpers
    // ============================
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

    onStartupProblemsChanged: {
        if (root.startupProblems.length > 0)
            problemsDialog.open()
    }

    Binding {
        target: Theme
        property: "performanceMode"
        value: SettingsStore.performanceMode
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

                ViewSlot { anchors.fill: parent; view: "wallpapers" }
                ViewSlot { anchors.fill: parent; view: "workshop" }
                ViewSlot { anchors.fill: parent; view: "logs" }
                ViewSlot { anchors.fill: parent; view: "settings" }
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
    }
}
