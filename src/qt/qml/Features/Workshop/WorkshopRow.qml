import QtQuick
import QtQuick.Layouts
import Wpe.Controls
import Wpe.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    required property string fileId
    required property string title
    required property string previewUrl
    required property bool approved
    required property int subscriptions
    required property int views
    required property var store
    readonly property int rowHeight: 136
    readonly property int rowPaddingX: 16
    readonly property int rowPaddingY: 12
    readonly property int rowSpacing: 16
    readonly property int rowBorderWidth: 1
    readonly property int rowRadius: 10
    readonly property int hoverDuration: 150
    readonly property int thumbSize: 110
    readonly property int thumbRadius: 8
    readonly property int thumbInset: 5
    readonly property int badgeSize: 14
    readonly property int approvedIconSize: 22
    readonly property int previewDuration: 350
    readonly property int shimmerDuration: 1400
    readonly property int brokenIconSize: 20
    readonly property int noPreviewIconSize: 24
    readonly property int infoSpacing: 8
    readonly property int metaSpacing: 6
    readonly property int statSpacing: 12
    readonly property int chipSpacing: 4
    readonly property int chipPaddingX: 8
    readonly property int chipPaddingY: 2
    readonly property int metaIconSize: 14
    readonly property int titleSize: 18
    readonly property int metaSize: 14
    readonly property int actionWidth: 48
    readonly property int statusIconSize: 22
    readonly property int subscribeSize: 36
    readonly property int subscribeIconSize: 22
    readonly property int subscribeDuration: 250
    readonly property real subscribeHoverScale: 1.1
    readonly property real subscribeIdleScale: 0.95
    readonly property real subscribeIdleOpacity: 0.7
    readonly property int progressSize: 36
    readonly property int progressBorderWidth: 2
    readonly property int progressIconSize: 18
    readonly property int progressTextSize: 12
    readonly property int fillDuration: 300
    readonly property real progressFillOpacity: 0.5
    readonly property color rowBackground: Qt.rgba(1, 1, 1, 0.02)
    readonly property color downloadedColor: "#4caf50"
    readonly property color downloadedBorder: Qt.rgba(76 / 255, 175 / 255, 80 / 255, 0.35)
    readonly property color downloadedTint: Qt.rgba(76 / 255, 175 / 255, 80 / 255, 0.12)
    readonly property color subscribeBackground: Qt.rgba(1, 1, 1, 0.12)
    readonly property color subscribeBorder: Qt.rgba(1, 1, 1, 0.15)
    readonly property color progressBackground: Qt.rgba(0, 0, 0, 0.2)
    readonly property var download: root.store.stateFor(root.fileId)
    readonly property bool hasPreview: root.previewUrl !== ""
    readonly property bool showProgress: root.download.isDownloading && !root.download.isDownloaded
    readonly property bool canSubscribe: !root.download.isSubscribed && !root.download.isDownloading
    readonly property bool hovered: rowArea.containsMouse

    // ============================
    // State
    // ============================
    property bool loaded: false
    property bool errored: false

    // ============================
    // Main logic
    // ============================
    height: root.rowHeight

    Rectangle {
        id: row

        anchors.fill: parent
        radius: root.rowRadius
        color: root.download.isDownloaded ? root.downloadedTint : root.rowBackground
        border.width: root.rowBorderWidth
        border.color: root.download.isDownloaded ? root.downloadedBorder : Theme.borderColor

        MouseArea {
            id: rowArea

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }

        Rectangle {
            anchors.fill: parent
            radius: root.rowRadius
            visible: root.hovered
            color: Theme.bgSurfaceHover
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.rowPaddingX
            anchors.rightMargin: root.rowPaddingX
            anchors.topMargin: root.rowPaddingY
            anchors.bottomMargin: root.rowPaddingY
            spacing: root.rowSpacing

            Rectangle {
                id: thumb

                Layout.preferredWidth: root.thumbSize
                Layout.preferredHeight: root.thumbSize
                Layout.alignment: Qt.AlignVCenter
                radius: root.thumbRadius
                color: root.progressBackground
                clip: true

                Image {
                    anchors.fill: parent
                    visible: root.hasPreview
                    source: root.previewUrl
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: root.thumbSize
                    sourceSize.height: root.thumbSize
                    opacity: root.loaded ? 1 : 0
                    scale: root.loaded ? 1 : 0.98
                    onStatusChanged: {
                        if (status === Image.Ready)
                            root.loaded = true
                        else if (status === Image.Error)
                            root.errored = true
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.duration(root.previewDuration)
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.duration(root.previewDuration)
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    visible: root.hasPreview && !root.loaded && !root.errored
                    color: Theme.bgSurface
                }

                Icon {
                    anchors.centerIn: parent
                    visible: root.errored
                    name: "broken_image"
                    size: root.brokenIconSize
                    color: Theme.textMuted
                }

                Icon {
                    anchors.centerIn: parent
                    visible: !root.hasPreview
                    name: "image_not_supported"
                    size: root.noPreviewIconSize
                    color: Theme.textMuted
                }

                Icon {
                    x: root.thumbInset
                    y: root.thumbInset
                    visible: root.approved
                    name: "emoji_events"
                    size: root.approvedIconSize
                    color: Theme.textColor
                }

                DownloadedBadge {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: root.thumbInset
                    anchors.rightMargin: root.thumbInset
                    visible: root.download.isSubscribed && root.download.isDownloaded
                    iconSize: root.badgeSize
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: root.infoSpacing

                Text {
                    Layout.fillWidth: true
                    text: root.title || root.fileId
                    color: Theme.textColor
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    font.family: Theme.fontFamily
                    font.pixelSize: root.titleSize
                    font.weight: Font.DemiBold
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.metaSpacing

                    RowLayout {
                        spacing: root.chipSpacing
                        opacity: 0.8

                        Icon {
                            name: "person"
                            size: root.metaIconSize
                            color: Theme.textMuted
                        }

                        Text {
                            text: "Unknown"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: root.metaSize
                        }
                    }

                    RowLayout {
                        spacing: root.statSpacing

                        StatChip {
                            iconName: "visibility"
                            label: Number(root.views).toLocaleString()
                        }

                        StatChip {
                            iconName: "favorite"
                            label: Number(root.subscriptions).toLocaleString()
                        }
                    }
                }
            }

            Item {
                Layout.preferredWidth: root.actionWidth
                Layout.fillHeight: true

                Rectangle {
                    id: progressCircle

                    anchors.centerIn: parent
                    visible: root.showProgress
                    width: root.progressSize
                    height: root.progressSize
                    radius: width / 2
                    color: root.progressBackground
                    border.width: root.progressBorderWidth
                    border.color: Theme.borderColor
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: parent.height * root.download.percent / 100
                        color: Theme.downloadProgress
                        opacity: root.progressFillOpacity

                        Behavior on height {
                            NumberAnimation {
                                duration: Theme.duration(root.fillDuration)
                            }
                        }
                    }

                    Icon {
                        anchors.centerIn: parent
                        visible: root.download.percent === 0
                        name: "hourglass_empty"
                        size: root.progressIconSize
                        color: Theme.textColor
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.download.percent !== 0
                        text: root.download.percent + "%"
                        color: Theme.colorWhite
                        font.family: Theme.fontFamily
                        font.pixelSize: root.progressTextSize
                        font.weight: Font.Black
                    }
                }

                Icon {
                    anchors.centerIn: parent
                    visible: root.download.isDownloaded
                    name: "cloud_done"
                    size: root.statusIconSize
                    color: root.downloadedColor
                }

                Icon {
                    anchors.centerIn: parent
                    visible: root.download.isSubscribed && !root.download.isDownloaded
                    name: "cloud_download"
                    size: root.statusIconSize
                    color: Theme.btnPrimaryBg
                    opacity: 0.8
                }

                Rectangle {
                    id: subscribeButton

                    anchors.centerIn: parent
                    visible: root.canSubscribe
                    width: root.subscribeSize
                    height: root.subscribeSize
                    radius: width / 2
                    color: subscribeArea.containsMouse ? Theme.btnPrimaryBg : root.subscribeBackground
                    border.width: 1
                    border.color: subscribeArea.containsMouse ? Theme.btnPrimaryHoverBg : root.subscribeBorder
                    opacity: root.hovered || subscribeArea.containsMouse ? 1 : root.subscribeIdleOpacity
                    scale: subscribeArea.containsMouse ? root.subscribeHoverScale : (root.hovered ? 1 : root.subscribeIdleScale)

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.duration(root.subscribeDuration)
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.duration(root.subscribeDuration)
                        }
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: "add"
                        size: root.subscribeIconSize
                        color: subscribeArea.containsMouse ? Theme.colorWhite : Theme.textColor
                    }

                    MouseArea {
                        id: subscribeArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.store.subscribe(root.fileId)
                    }
                }
            }
        }
    }
}
