import QtQuick
import LwpeGui.Controls
import LwpeGui.Layout
import LwpeGui.Theme
import "FilterCatalog.js" as Catalog
import "FilterQuery.js" as Query
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int gapRight: 15
    readonly property int marginY: 15
    readonly property int minPanelWidth: 200
    readonly property int maxPanelWidth: 600
    readonly property int openDuration: 350
    readonly property int contentDuration: 400
    readonly property real contentOffsetX: -20
    readonly property color headerTint: Qt.rgba(1, 1, 1, 0.03)
    readonly property int headerPaddingX: 15
    readonly property int headerPaddingY: 12
    readonly property int headerActionsGap: 6
    readonly property int titleSize: 15
    readonly property int contentPadding: 12
    readonly property int resetLabelSize: 13
    readonly property int borderWidth: 1

    // ============================
    // Inputs
    // ============================
    required property var filterModel
    required property var i18n
    property bool show: true
    property var hiddenCategories: []

    signal closeRequested()

    // ============================
    // State
    // ============================
    readonly property var categories: Catalog.CATEGORIES.filter(category => root.hiddenCategories.indexOf(category.internalKey) === -1)
    readonly property var filters: root.filterModel.filters
    readonly property var searchTags: Query.searchParameters(root.filters, root.categories)
    readonly property var requiredTags: root.searchTags.required
    readonly property var excludedTags: root.searchTags.excluded

    // ============================
    // Main logic
    // ============================
    width: root.show ? Navigation.filterPanelWidth + root.gapRight : 0
    clip: true

    Behavior on width {
        enabled: !resizer.resizing
        NumberAnimation {
            duration: Theme.duration(root.openDuration)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }
    }

    Rectangle {
        id: panel

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: root.marginY
        anchors.bottomMargin: root.marginY
        width: Navigation.filterPanelWidth
        radius: Theme.radiusMd
        color: Theme.bgSurface
        clip: true
        opacity: root.show ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.duration(root.openDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: root.borderWidth
            color: Theme.borderColor
            visible: root.show
        }

        Item {
            id: inner

            width: panel.width
            height: panel.height
            x: root.show ? 0 : root.contentOffsetX
            opacity: root.show ? 1 : 0

            Behavior on x {
                NumberAnimation {
                    duration: Theme.duration(root.contentDuration)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.duration(root.contentDuration)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }

            Rectangle {
                id: header

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: Math.max(headerTitle.implicitHeight, headerActions.implicitHeight) + root.headerPaddingY * 2
                color: root.headerTint

                Text {
                    id: headerTitle

                    x: root.headerPaddingX
                    anchors.verticalCenter: parent.verticalCenter
                    text: Strings.tr(root.i18n, "filter.ui.filters")
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.titleSize
                    font.weight: Font.DemiBold
                }

                Row {
                    id: headerActions

                    anchors.right: parent.right
                    anchors.rightMargin: root.headerPaddingX
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.headerActionsGap

                    FilterButton {
                        label: Strings.tr(root.i18n, "filter.ui.reset")
                        iconName: "restart_alt"
                        variant: "secondary"
                        paddingH: 8
                        paddingV: 4
                        labelPixelSize: root.resetLabelSize
                        onClicked: root.filterModel.reset()
                    }

                    FilterButton {
                        label: Strings.tr(root.i18n, "filter.ui.apply")
                        iconName: "done"
                        variant: "primary"
                        paddingH: 12
                        paddingV: 4
                        labelPixelSize: root.resetLabelSize
                        onClicked: root.closeRequested()
                    }

                    FilterButton {
                        iconName: "close"
                        variant: "secondary"
                        paddingH: 4
                        paddingV: 4
                        onClicked: root.closeRequested()
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: root.borderWidth
                    color: Theme.borderColor
                }
            }

            Flickable {
                id: flick

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: header.bottom
                anchors.bottom: parent.bottom
                contentWidth: width
                contentHeight: sections.height + root.contentPadding * 2
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: sections

                    x: root.contentPadding
                    y: root.contentPadding
                    width: flick.width - root.contentPadding * 2

                    Repeater {
                        model: root.categories

                        delegate: FilterCategorySection {
                            required property var modelData

                            width: sections.width
                            category: modelData
                            tags: root.filters[modelData.internalKey] || {}
                            i18n: root.i18n
                            onToggleRequested: (item) => root.filterModel.toggleTag(modelData.internalKey, item)
                            onSetItemsRequested: (items, state) => root.filterModel.setTags(modelData.internalKey, items, state)
                        }
                    }
                }
            }

            SmoothWheelScroll {
                flickable: flick
            }

            AppScrollBar {
                flickable: flick
                anchors.right: parent.right
                anchors.top: flick.top
                anchors.bottom: flick.bottom
            }
        }

        ResizeHandle {
            id: resizer

            position: "right"
            minWidth: root.minPanelWidth
            maxWidth: root.maxPanelWidth
            visible: root.show
            calculateWidth: (sceneX) => resizer.clampWidth(sceneX - panel.mapToScene(Qt.point(0, 0)).x)
            onResized: (newWidth) => Navigation.filterPanelWidth = Math.round(newWidth)
        }
    }
}
