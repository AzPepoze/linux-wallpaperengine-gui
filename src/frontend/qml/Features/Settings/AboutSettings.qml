import QtQuick
import QtQuick.Effects
import LwpeGui.Theme
import LwpeGui.Controls
import "SettingsSchema.js" as Schema

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var desktop
    property string appVersion: "..."
    readonly property bool narrow: Window.width <= Schema.mobileBreakpoint
    readonly property int cardPaddingY: 40
    readonly property int cardPaddingX: narrow ? 24 : 40
    readonly property int cardRadius: Theme.radiusXl
    readonly property int logoSize: 120
    readonly property int logoRadius: 30
    readonly property int descriptionMaxWidth: 500
    readonly property int sectionGap: 32
    readonly property int linkGap: 12
    readonly property int linkPadding: 16
    readonly property int linkRadius: Theme.radiusLg
    readonly property int linkIconBox: 32
    readonly property int linkIconSize: 20
    readonly property int chevronSize: 14
    readonly property var links: [
        { label: Strings.t("settings.about.repository"), url: "https://github.com/AzPepoze/linux-wallpaperengine-gui", icon: "github" },
        { label: Strings.t("settings.about.reportIssue"), url: "https://github.com/AzPepoze/linux-wallpaperengine-gui/issues", icon: "bug_report" },
        { label: "linux-wallpaperengine", url: "https://github.com/Almamu/linux-wallpaperengine", icon: "terminal" },
        { label: Strings.t("settings.about.checkRelease"), url: "https://github.com/AzPepoze/linux-wallpaperengine-gui/releases", icon: "update" }
    ]

    // ============================
    // Helpers
    // ============================

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: root.sectionGap

    Rectangle {
        width: parent.width
        height: root.narrow
            ? appLogo.height + root.sectionGap + appDetails.height + root.cardPaddingY * 2
            : Math.max(root.logoSize, appDetails.height) + root.cardPaddingY * 2
        radius: root.cardRadius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Theme.primaryRawRgb, 0.1) }
            GradientStop { position: 1; color: Qt.alpha(Theme.primaryRawRgb, 0.02) }
        }

        Item {
            anchors.fill: parent

            Rectangle {
                id: appLogo

                x: root.narrow ? (parent.width - width) / 2 : root.cardPaddingX
                y: root.narrow ? root.cardPaddingY : (parent.height - height) / 2
                width: root.logoSize
                height: root.logoSize
                radius: root.logoRadius
                color: Theme.bgSurface
                border.width: 1
                border.color: Theme.borderColor
                clip: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: Qt.rgba(0, 0, 0, 0.3)
                    shadowBlur: 1
                    blurMax: 32
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 12
                    shadowOpacity: 1
                }

                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectFit
                    source: "assets/app-icon.png"
                }
            }

            Column {
                id: appDetails

                x: root.narrow ? root.cardPaddingX : root.cardPaddingX + root.logoSize + root.sectionGap
                y: root.narrow ? root.cardPaddingY + root.logoSize + root.sectionGap : (parent.height - height) / 2
                width: parent.width - x - root.cardPaddingX
                spacing: 0

                Text {
                    width: parent.width
                    horizontalAlignment: root.narrow ? Text.AlignHCenter : Text.AlignLeft
                    text: "Linux Wallpaper Engine GUI"
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 35
                    font.weight: Font.Black
                    font.letterSpacing: -1.41
                }

                Item {
                    width: 1
                    height: 12
                }

                Item {
                    width: parent.width
                    height: versionBadge.height

                    Rectangle {
                        id: versionBadge

                        x: root.narrow ? (parent.width - width) / 2 : 0
                        implicitWidth: versionText.implicitWidth + 24
                        implicitHeight: versionText.implicitHeight + 8
                        radius: Theme.radiusFull
                        color: Theme.btnPrimaryBg

                        Text {
                            id: versionText

                            anchors.centerIn: parent
                            text: "v" + root.appVersion
                            color: Theme.btnPrimaryText
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.weight: Font.ExtraBold
                            font.letterSpacing: 0.68
                        }
                    }
                }

                Item {
                    width: 1
                    height: 20
                }

                Text {
                    width: Math.min(parent.width, root.descriptionMaxWidth)
                    x: root.narrow ? (parent.width - width) / 2 : 0
                    horizontalAlignment: root.narrow ? Text.AlignHCenter : Text.AlignLeft
                    text: Strings.t("settings.about.description", { link: "<a href=\"https://github.com/Almamu/linux-wallpaperengine\">linux-wallpaperengine</a>" })
                    textFormat: Text.RichText
                    color: Theme.textMuted
                    linkColor: Theme.btnPrimaryBg
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    wrapMode: Text.WordWrap
                    lineHeight: 1.6
                    lineHeightMode: Text.ProportionalHeight
                    onLinkActivated: link => root.desktop.openUrl(link)
                }
            }
        }
    }

    Column {
        width: parent.width
        spacing: 16

        Text {
            text: Strings.t("settings.about.links")
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.weight: Font.Bold
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 1.44
        }

        Grid {
            width: parent.width
            columns: 2
            spacing: root.linkGap

            Repeater {
                model: root.links

                Rectangle {
                    id: link

                    required property var modelData

                    width: (parent.width - root.linkGap) / 2
                    height: root.linkIconBox + root.linkPadding * 2
                    radius: root.linkRadius
                    color: hover.hovered ? Theme.bgSurfaceHover : Theme.bgSurface
                    border.width: 1
                    border.color: hover.hovered || activeFocus ? Theme.btnPrimaryBg : Theme.borderColor
                    activeFocusOnTab: true
                    transform: Translate {
                        y: hover.hovered ? -2 : 0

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

                    Keys.onReturnPressed: root.desktop.openUrl(link.modelData.url)
                    Keys.onEnterPressed: root.desktop.openUrl(link.modelData.url)
                    Keys.onSpacePressed: root.desktop.openUrl(link.modelData.url)

                    HoverHandler {
                        id: hover
                    }

                    TapHandler {
                        onTapped: root.desktop.openUrl(link.modelData.url)
                    }

                    Row {
                        x: root.linkPadding
                        width: parent.width - root.linkPadding * 2
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.linkPadding

                        Rectangle {
                            width: root.linkIconBox
                            height: root.linkIconBox
                            radius: Theme.radiusSm
                            color: Qt.alpha(Theme.primaryRawRgb, 0.1)

                            Image {
                                width: root.linkIconSize
                                height: root.linkIconSize
                                anchors.centerIn: parent
                                visible: link.modelData.icon === "github"
                                source: "assets/github.svg"
                                sourceSize.width: root.linkIconSize
                                sourceSize.height: root.linkIconSize
                            }

                            Icon {
                                anchors.centerIn: parent
                                visible: link.modelData.icon !== "github"
                                name: link.modelData.icon
                                size: root.linkIconSize
                                color: Theme.btnPrimaryBg
                            }
                        }

                        Row {
                            width: parent.width - parent.spacing - root.linkIconBox
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                width: parent.width - chevron.width
                                text: link.modelData.label
                                color: hover.hovered ? Theme.btnPrimaryBg : Theme.textColor
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold

                                Behavior on color {
                                    EasedColorAnimation {
                                        duration: Theme.durationBase
                                    }
                                }
                            }

                            Icon {
                                id: chevron

                                name: "chevron_right"
                                size: root.chevronSize
                                opacity: 0.3
                            }
                        }
                    }
                }
            }
        }
    }

    Column {
        width: parent.width
        spacing: 0

        Item {
            width: 1
            height: 20
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.borderColor
        }

        Item {
            width: 1
            height: 32
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Strings.t("settings.about.builtWith")
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: 14
        }

        Item {
            width: 1
            height: 8
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Strings.t("settings.about.wrapper", { name: "<b>linux-wallpaperengine</b>" })
            textFormat: Text.RichText
            color: Theme.textMuted
            opacity: 0.7
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.italic: true
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Strings.t("settings.about.license")
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: 14
        }
    }
}
