import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Wpe.Theme
import Wpe.Controls
import "SettingsSchema.js" as Schema

Item {
    id: root

    // ============================
    // Config
    // ============================

    required property var store
    required property var i18n
    required property var tr
    required property var desktop
    property string appVersion: "..."
    property var detectedPaths: Schema.emptyDetectedPaths
    readonly property int sidebarPaddingX: 12
    readonly property int sidebarPaddingY: 40
    readonly property int headerPaddingX: 20
    readonly property int headerPaddingBottom: 40
    readonly property int navGap: 20
    readonly property int actionPaddingTop: 24
    readonly property int actionPaddingX: 8
    readonly property int actionPaddingY: 14
    readonly property int actionRadius: Theme.radiusLg
    readonly property int sectionGap: 64
    readonly property int scrollMaskTop: 60
    readonly property real scrollMaskBottom: 0.05
    readonly property real glowAlpha: 0.05
    readonly property real glowRadiusRatio: 0.4
    readonly property real visibilityRatio: 0.5
    readonly property int loadingSpinnerSize: 40
    readonly property int loadingSpinnerThickness: 3
    readonly property int loadingSpinnerDuration: 1000
    readonly property real wrapperWidth: Math.min(Schema.contentMaxWidth, scroller.width)
    readonly property var sectionKeys: ({
        general: "settings.sectionGeneral",
        engine: "settings.sectionEngine",
        audio: "settings.sectionAudio",
        interaction: "settings.sectionInteraction",
        executable: "settings.sectionExecutable",
        advanced: "settings.sectionAdvanced",
        about: "settings.sectionAbout"
    })
    readonly property var sectionIcons: ({
        general: "monitor",
        engine: "wallpaper",
        audio: "volume_up",
        interaction: "mouse",
        executable: "folder",
        advanced: "settings",
        about: "info"
    })
    readonly property var navGroups: [
        { labelKey: "settings.groupUi", sectionIds: ["general"] },
        { labelKey: "settings.groupEngine", sectionIds: ["engine", "audio", "interaction", "executable"] },
        { labelKey: "settings.groupApplication", sectionIds: ["advanced", "about"] }
    ]
    readonly property var sectionItems: contentLoader.item ? contentLoader.item.sectionItems : []

    // ============================
    // State
    // ============================

    property string activeId: "general"

    // ============================
    // Helpers
    // ============================

    signal actionRequested(string action, var payload)

    function navItems(ids) {
        return ids.map(function (id) {
            return { id: id, label: root.tr(root.sectionKeys[id]), icon: root.sectionIcons[id] }
        })
    }

    function sectionById(id) {
        return root.sectionItems.find(function (section) {
            return section.sectionId === id
        })
    }

    function scrollToSection(id) {
        const section = root.sectionById(id)
        if (!section)
            return
        const target = contentLoader.y + section.y - Schema.sectionScrollMarginTop
        scrollAnimation.to = Math.max(0, Math.min(target, scroller.contentHeight - scroller.height))
        root.activeId = id
        scrollAnimation.restart()
    }

    function updateActiveSection() {
        if (!contentLoader.item)
            return
        for (const section of root.sectionItems) {
            const top = contentLoader.y + section.y - scroller.contentY
            const visible = Math.min(top + section.height, scroller.height) - Math.max(top, 0)
            if (visible >= section.height * root.visibilityRatio) {
                root.activeId = section.sectionId
            }
        }
    }

    // ============================
    // Main logic
    // ============================

    SettingsState {
        id: settingsState

        store: root.store
    }

    Item {
        id: sidebar

        width: Schema.sidebarWidth
        height: root.height

        Item {
            id: header

            x: root.sidebarPaddingX
            y: root.sidebarPaddingY
            width: sidebar.width - root.sidebarPaddingX * 2
            height: titleColumn.height + root.headerPaddingBottom

            Column {
                id: titleColumn

                x: root.headerPaddingX
                width: parent.width - root.headerPaddingX * 2
                spacing: 6

                Text {
                    text: root.tr("settings.title")
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 29
                    font.weight: Font.Black
                    font.letterSpacing: -0.86
                }

                Text {
                    text: root.tr("settings.subtitle")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }
            }
        }

        Flickable {
            id: navScroll

            x: root.sidebarPaddingX
            y: header.y + header.height
            width: sidebar.width - root.sidebarPaddingX * 2
            height: Math.max(0, actions.y - y)
            clip: true
            contentWidth: width
            contentHeight: nav.height
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: nav

                width: navScroll.width
                spacing: root.navGap

                Repeater {
                    model: root.navGroups

                    SettingsNavGroup {
                        required property var modelData

                        title: root.tr(modelData.labelKey)
                        items: root.navItems(modelData.sectionIds)
                        activeId: root.activeId
                        onSelected: id => root.scrollToSection(id)
                    }
                }
            }
        }

        SmoothWheelScroll {
            flickable: navScroll
        }

        AppScrollBar {
            flickable: navScroll
        }

        Item {
            id: actions

            x: root.sidebarPaddingX
            y: sidebar.height - root.sidebarPaddingY - height
            width: sidebar.width - root.sidebarPaddingX * 2
            height: root.actionPaddingTop + openConfigButton.height

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.borderColor
            }

            Rectangle {
                id: openConfigButton

                x: root.actionPaddingX
                y: root.actionPaddingTop
                width: parent.width - root.actionPaddingX * 2
                height: configLabel.implicitHeight + root.actionPaddingY * 2
                radius: root.actionRadius
                color: configArea.containsMouse ? Theme.bgSurfaceHover : Theme.bgSurface
                border.width: 1
                border.color: configArea.containsMouse || activeFocus ? Theme.textMuted : Theme.borderColor
                activeFocusOnTab: true
                transform: Translate {
                    y: configArea.containsMouse ? -1 : 0

                    Behavior on y {
                        NumberAnimation {
                            duration: Theme.durationBase
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.bezierCurve
                        }
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.durationBase
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.bezierCurve
                    }
                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.durationBase
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.bezierCurve
                    }
                }

                Keys.onReturnPressed: root.actionRequested("openConfig", null)
                Keys.onEnterPressed: root.actionRequested("openConfig", null)
                Keys.onSpacePressed: root.actionRequested("openConfig", null)

                Text {
                    id: configLabel

                    anchors.centerIn: parent
                    text: root.tr("settings.openConfig")
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Bold
                }

                MouseArea {
                    id: configArea

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.actionRequested("openConfig", null)
                }
            }
        }
    }

    Item {
        id: main

        x: Schema.sidebarWidth
        width: root.width - Schema.sidebarWidth
        height: root.height

        Shape {
            id: mainGlow

            anchors.fill: parent

            ShapePath {
                startX: 0
                startY: 0

                PathLine { x: mainGlow.width; y: 0 }
                PathLine { x: mainGlow.width; y: mainGlow.height }
                PathLine { x: 0; y: mainGlow.height }
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: mainGlow.width
                    centerY: 0
                    focalX: mainGlow.width
                    focalY: 0
                    centerRadius: Math.sqrt(mainGlow.width * mainGlow.width + mainGlow.height * mainGlow.height) * root.glowRadiusRatio
                    spread: Gradient.PadSpread

                    GradientStop { position: 0; color: Qt.alpha(Theme.primaryRawRgb, root.glowAlpha) }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
        }

        Flickable {
            id: scroller

            anchors.fill: parent
            clip: true
            contentWidth: width
            contentHeight: contentLoader.y + contentLoader.height + Schema.contentPaddingBottom
            boundsBehavior: Flickable.StopAtBounds
            onContentYChanged: root.updateActiveSection()

            Loader {
                id: contentLoader

                x: (scroller.width - root.wrapperWidth) / 2 + Schema.contentPaddingX
                y: Schema.contentPaddingTop
                width: root.wrapperWidth - Schema.contentPaddingX * 2
                height: item ? item.implicitHeight : 0
                active: settingsState.loaded
                sourceComponent: contentComponent
            }

            Component {
                id: contentComponent

                Column {
                    id: column

                    property var sectionItems: [
                        generalSection, engineSection, audioSection, interactionSection, executableSection, advancedSection, aboutSection
                    ]

                    width: parent ? parent.width : 0
                    spacing: root.sectionGap

                    SettingsSection {
                        id: generalSection

                        sectionId: "general"
                        title: root.tr(root.sectionKeys.general)

                        GeneralSettings {
                            settings: settingsState
                            tr: root.tr
                            i18n: root.i18n
                            onActionRequested: (action, payload) => root.actionRequested(action, payload)
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: engineSection

                        sectionId: "engine"
                        title: root.tr(root.sectionKeys.engine)

                        WallpaperEngineSettings {
                            settings: settingsState
                            tr: root.tr
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: audioSection

                        sectionId: "audio"
                        title: root.tr(root.sectionKeys.audio)

                        AudioSettings {
                            settings: settingsState
                            tr: root.tr
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: interactionSection

                        sectionId: "interaction"
                        title: root.tr(root.sectionKeys.interaction)

                        InteractionSettings {
                            settings: settingsState
                            tr: root.tr
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: executableSection

                        sectionId: "executable"
                        title: root.tr(root.sectionKeys.executable)

                        ExecutableSettings {
                            settings: settingsState
                            tr: root.tr
                            desktop: root.desktop
                            detectedPaths: root.detectedPaths
                            onActionRequested: (action, payload) => root.actionRequested(action, payload)
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: advancedSection

                        sectionId: "advanced"
                        title: root.tr(root.sectionKeys.advanced)

                        AdvancedSettings {
                            settings: settingsState
                            tr: root.tr
                            desktop: root.desktop
                            onActionRequested: (action, payload) => root.actionRequested(action, payload)
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: aboutSection

                        sectionId: "about"
                        title: root.tr(root.sectionKeys.about)

                        AboutSettings {
                            desktop: root.desktop
                            appVersion: root.appVersion
                        }
                    }

                    SettingsDivider {}
                }
            }

        }

        SmoothWheelScroll {
            flickable: scroller
        }

        AppScrollBar {
            flickable: scroller
        }

        EdgeFadeMask {
            objectName: "scrollFadeMask"
            source: scroller
            maskEnabled: settingsState.value(Schema.keys.enableScrollMask) === true
            anchors.fill: scroller
            fadeTopPx: root.scrollMaskTop
            fadeBottomRatio: root.scrollMaskBottom
        }

        Column {
            anchors.centerIn: parent
            spacing: 20
            visible: !settingsState.loaded

            Item {
                x: (parent.width - width) / 2
                width: root.loadingSpinnerSize
                height: root.loadingSpinnerSize

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Theme.bgSurface
                        strokeWidth: root.loadingSpinnerThickness

                        PathAngleArc {
                            centerX: root.loadingSpinnerSize / 2
                            centerY: root.loadingSpinnerSize / 2
                            radiusX: root.loadingSpinnerSize / 2 - root.loadingSpinnerThickness / 2
                            radiusY: root.loadingSpinnerSize / 2 - root.loadingSpinnerThickness / 2
                            startAngle: 0
                            sweepAngle: 360
                        }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Theme.btnPrimaryBg
                        strokeWidth: root.loadingSpinnerThickness

                        PathAngleArc {
                            centerX: root.loadingSpinnerSize / 2
                            centerY: root.loadingSpinnerSize / 2
                            radiusX: root.loadingSpinnerSize / 2 - root.loadingSpinnerThickness / 2
                            radiusY: root.loadingSpinnerSize / 2 - root.loadingSpinnerThickness / 2
                            startAngle: -135
                            sweepAngle: 90
                        }
                    }
                }

                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: root.loadingSpinnerDuration
                    loops: Animation.Infinite
                    running: !settingsState.loaded
                }
            }

            Text {
                text: root.tr("settings.loading")
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: 16
            }
        }
    }

    NumberAnimation {
        id: scrollAnimation

        target: scroller
        property: "contentY"
        duration: Theme.durationSlow
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.bezierCurve
    }
}
