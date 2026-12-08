import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Window
import Wpe.Controls
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property var navItems: [
        { view: "wallpapers", icon: "home", key: "topbar.home" },
        { view: "workshop", icon: "storefront", key: "topbar.workshop" },
        { view: "logs", icon: "history", key: "topbar.logs" },
        { view: "settings", icon: "settings", key: "topbar.settings" }
    ]
    readonly property int minHeight: 60
    readonly property int paddingY: 8
    readonly property int paddingX: 20
    readonly property int capsulePadding: 6
    readonly property int buttonWidth: 44
    readonly property int buttonHeight: 36
    readonly property int buttonRadius: 10
    readonly property int capsuleRadius: 12
    readonly property int steamPaddingX: 12
    readonly property int steamPaddingY: 6
    readonly property int steamGap: 8
    readonly property int steamIconSize: 18
    readonly property int steamPollMs: 5000
    readonly property real steamLabelSize: 13.6
    readonly property real navOpacity: 0.8
    readonly property int indicatorMs: 320

    // ============================
    // State
    // ============================
    property bool steamRunning: false

    // Optional sync probe: a function returning true when Steam runs. Null keeps the status Disconnected.
    property var steamProbe: null

    readonly property int selectedIndex: navIndex(Navigation.activeView)

    // ============================
    // Helpers
    // ============================
    function navIndex(view) {
        for (let i = 0; i < root.navItems.length; ++i) {
            if (root.navItems[i].view === view)
                return i
        }
        return -1
    }

    function pollSteam() {
        if (typeof root.steamProbe === "function")
            root.steamRunning = root.steamProbe() === true
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: Math.max(root.minHeight, capsule.height + root.paddingY * 2)

    readonly property bool windowVisible: Window.window !== null && Window.window.visible

    Timer {
        interval: root.steamPollMs
        running: root.visible && root.windowVisible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.pollSteam()
    }

    Item {
        id: steamStatus

        x: root.paddingX
        anchors.verticalCenter: parent.verticalCenter
        width: steamRow.width + root.steamPaddingX * 2
        height: steamRow.height + root.steamPaddingY * 2

        Row {
            id: steamRow

            anchors.centerIn: parent
            spacing: root.steamGap

            Image {
                id: steamIcon

                width: root.steamIconSize
                height: root.steamIconSize
                anchors.verticalCenter: parent.verticalCenter
                source: "icons/steam.png"
                sourceSize.width: root.steamIconSize * 2
                sourceSize.height: root.steamIconSize * 2
                smooth: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: Theme.colorWhite
                    shadowEnabled: true
                    shadowColor: root.steamRunning ? Theme.successBg : Theme.errorBg
                    shadowBlur: 0.5
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Strings.t(root.steamRunning ? "topbar.connected" : "topbar.disconnected")
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.steamLabelSize
            }
        }
    }

    Rectangle {
        id: capsule

        readonly property real indicatorLeft: root.capsulePadding + Math.max(0, root.selectedIndex) * root.buttonWidth

        anchors.centerIn: parent
        width: root.capsulePadding * 2 + root.navItems.length * root.buttonWidth
        height: root.buttonHeight + root.capsulePadding * 2
        radius: root.capsuleRadius
        color: "transparent"

        Rectangle {
            id: indicator

            x: capsule.indicatorLeft
            y: root.capsulePadding
            width: root.buttonWidth
            height: capsule.height - root.capsulePadding * 2
            radius: root.buttonRadius
            color: Theme.btnPrimaryBg
            border.width: 1
            border.color: Theme.mix(Theme.btnPrimaryBg, Theme.colorWhite, 0.5)

            Behavior on x {
                NumberAnimation {
                    duration: Theme.duration(root.indicatorMs)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.springCurve
                }
            }
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: root.capsulePadding
            anchors.verticalCenter: parent.verticalCenter

            Repeater {
                model: root.navItems

                delegate: Item {
                    id: navButton

                    required property var modelData
                    required property int index
                    readonly property bool active: Navigation.activeView === modelData.view

                    width: root.buttonWidth
                    height: root.buttonHeight

                    Icon {
                        anchors.centerIn: parent
                        name: navButton.modelData.icon
                        size: 20
                        opacity: navButton.active || hover.hovered ? 1 : root.navOpacity
                    }

                    HoverHandler {
                        id: hover
                    }

                    TapHandler {
                        onTapped: Navigation.setView(navButton.modelData.view)
                    }

                    ToolTip.visible: hover.hovered
                    ToolTip.text: Strings.t(navButton.modelData.key)
                }
            }
        }
    }
}
