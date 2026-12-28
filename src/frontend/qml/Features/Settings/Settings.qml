import QtQuick
import QtQuick.Controls
import LwpeGui.Theme
import LwpeGui.Controls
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
    property var engineOptionGroups: []
    property var engineSettingGroups: []
    readonly property int sidebarPaddingX: 12
    readonly property int sidebarPaddingY: 40
    readonly property int headerPaddingX: 20
    readonly property int headerPaddingBottom: 40
    readonly property int navGap: 20
    readonly property int navScrollBarGap: 14
    readonly property int actionPaddingTop: 24
    readonly property int actionPaddingX: 8
    readonly property int actionPaddingY: 14
    readonly property int actionRadius: Theme.radiusLg
    readonly property int sectionGap: 64
    readonly property int scrollMaskTop: 60
    readonly property real scrollMaskBottom: 0.05
    readonly property real readingLineRatio: 0.3
    readonly property int loadingSpinnerSize: 40
    readonly property int loadingSpinnerThickness: 3
    readonly property real wrapperWidth: Math.min(Schema.contentMaxWidth, scroller.width)
    readonly property var sectionKeys: ({
        general: "settings.sectionGeneral",
        engine: "settings.sectionEngine",
        audio: "settings.sectionAudio",
        interaction: "settings.sectionInteraction",
        engineAdvanced: "settings.sectionAdvanced",
        executable: "settings.sectionExecutable",
        advanced: "settings.sectionAdvanced",
        about: "settings.sectionAbout"
    })
    readonly property var sectionIcons: ({
        general: "monitor",
        engine: "wallpaper",
        audio: "volume_up",
        interaction: "mouse",
        engineAdvanced: "tune",
        executable: "folder",
        advanced: "settings",
        about: "info"
    })
    readonly property var navGroups: [
        { labelKey: "settings.groupUi", sectionIds: ["general"] },
        { labelKey: "settings.groupEngine", sectionIds: ["engine", "audio", "interaction", "engineAdvanced", "executable"] },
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

    function forwardWheel(event) {
        pageWheel.handleWheel(event)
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

    // The active section is the last one that starts above the reading line; at the end of the page it is the last one.
    function updateActiveSection() {
        if (!contentLoader.item || scrollAnimation.running)
            return
        const atEnd = scroller.contentY >= scroller.contentHeight - scroller.height - 1
        const readingLine = scroller.contentY + scroller.height * root.readingLineRatio
        let current = root.activeId
        for (const section of root.sectionItems) {
            if (atEnd || contentLoader.y + section.y <= readingLine)
                current = section.sectionId
        }
        root.activeId = current
    }

    // ============================
    // Main logic
    // ============================

    SettingsState {
        id: settingsState

        store: root.store
    }

    EngineOptionSettings {
        id: engineSettingsState

        base: settingsState
        groups: root.engineOptionGroups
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
            anchors.top: navScroll.top
            anchors.bottom: navScroll.bottom
            anchors.right: navScroll.right
            anchors.rightMargin: -root.navScrollBarGap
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
                        generalSection, engineSection, audioSection, interactionSection, engineAdvancedSection, executableSection, advancedSection, aboutSection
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
                            engineSettings: engineSettingsState
                            optionGroups: root.engineOptionGroups
                            settingGroups: root.engineSettingGroups
                            tr: root.tr
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: audioSection

                        sectionId: "audio"
                        title: root.tr(root.sectionKeys.audio)

                        AudioSettings {
                            engineSettings: engineSettingsState
                            optionGroups: root.engineOptionGroups
                            settingGroups: root.engineSettingGroups
                            tr: root.tr
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: interactionSection

                        sectionId: "interaction"
                        title: root.tr(root.sectionKeys.interaction)

                        InteractionSettings {
                            engineSettings: engineSettingsState
                            optionGroups: root.engineOptionGroups
                            settingGroups: root.engineSettingGroups
                            tr: root.tr
                        }
                    }

                    SettingsDivider {}

                    SettingsSection {
                        id: engineAdvancedSection

                        sectionId: "engineAdvanced"
                        title: root.tr(root.sectionKeys.engineAdvanced)

                        EngineAdvancedSettings {
                            settings: settingsState
                            engineSettings: engineSettingsState
                            optionGroups: root.engineOptionGroups
                            settingGroups: root.engineSettingGroups
                            tr: root.tr
                            desktop: root.desktop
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
                            engineImplementation: root.detectedPaths.engineImplementation
                        }
                    }

                    SettingsDivider {}
                }
            }

        }

        SmoothWheelScroll {
            id: pageWheel

            flickable: scroller
        }

        AppScrollBar {
            anchors.top: scroller.top
            anchors.bottom: scroller.bottom
            anchors.right: scroller.right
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

            Spinner {
                anchors.horizontalCenter: parent.horizontalCenter
                spinnerSize: root.loadingSpinnerSize
                thickness: root.loadingSpinnerThickness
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
