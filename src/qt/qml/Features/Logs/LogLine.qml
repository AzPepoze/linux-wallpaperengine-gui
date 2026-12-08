import QtQuick
import QtQuick.Controls
import Wpe.Theme
import "LogText.js" as LogText

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property bool wrapText: true
    property string searchText: ""
    property real viewportWidth: 0

    required property int index
    required property string timeOnly
    required property string dateOnly
    required property string prefix
    required property string level
    required property string message

    readonly property int paddingX: 8
    readonly property int paddingY: 4
    readonly property int borderWidth: 3
    readonly property int rowRadius: 4
    readonly property int lineNoWidth: 32
    readonly property int lineNoGap: 8
    readonly property int lineNoDividerWidth: 1
    readonly property int timeWidth: 60
    readonly property int prefixWidth: 76
    readonly property int columnGap: 8
    readonly property real fontSize: 12
    readonly property real prefixFontSize: 11.2
    readonly property real lineHeightRatio: 1.5
    readonly property int prefixRadius: 3
    readonly property int prefixPaddingX: 6
    readonly property color lineNoText: Qt.rgba(1, 1, 1, 0.5)
    readonly property color lineNoDivider: Qt.rgba(1, 1, 1, 0.15)
    readonly property color timeText: Qt.rgba(1, 1, 1, 0.7)
    readonly property color hoverFill: Qt.rgba(1, 1, 1, 0.04)
    readonly property color successHoverFill: Qt.rgba(1, 1, 1, 0.03)
    readonly property color errorFill: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.06)
    readonly property color errorHoverFill: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.1)
    readonly property color warningFill: Qt.rgba(1, 193 / 255, 7 / 255, 0.06)
    readonly property color warningHoverFill: Qt.rgba(1, 193 / 255, 7 / 255, 0.1)
    readonly property color backendPrefixFill: Qt.rgba(40 / 255, 167 / 255, 69 / 255, 0.25)
    readonly property color electronPrefixFill: Theme.bgPrimaryTranslucent
    readonly property color wallpaperPrefixFill: Qt.rgba(23 / 255, 162 / 255, 184 / 255, 0.2)
    readonly property color frontendPrefixFill: Theme.playlistHighlight
    readonly property color electronPrefixText: "#72b6ff"
    readonly property color wallpaperPrefixText: "#33b5e5"
    readonly property color frontendPrefixText: "#c58cff"
    readonly property color backendPrefixText: Theme.mix(Theme.successBg, Theme.colorWhite, 0.4)
    readonly property var levelPalette: ({
        error: Theme.errorColor,
        warning: Theme.mix(Theme.warnBg, Theme.colorWhite, 0.2),
        success: Theme.mix(Theme.successBg, Theme.colorWhite, 0.3),
        highlight: Qt.rgba(1, 235 / 255, 59 / 255, 0.3),
        highlightText: Theme.colorWhite
    })
    readonly property real contentX: borderWidth + paddingX
    readonly property real fixedColumnsWidth: lineNoWidth + lineNoGap + lineNoDividerWidth + lineNoGap
        + timeWidth + columnGap + prefixWidth + columnGap
    readonly property real neededWidth: contentX + content.implicitWidth + paddingX

    // ============================
    // Helpers
    // ============================
    function levelBorder() {
        switch (root.level) {
        case "error": return Theme.errorColor
        case "warning": return Theme.warnBg
        case "success": return Theme.successBg
        default: return "transparent"
        }
    }

    function levelFill(hovered) {
        switch (root.level) {
        case "error": return hovered ? root.errorHoverFill : root.errorFill
        case "warning": return hovered ? root.warningHoverFill : root.warningFill
        case "success": return hovered ? root.successHoverFill : "transparent"
        default: return hovered ? root.hoverFill : "transparent"
        }
    }

    function prefixFill() {
        switch (root.prefix.toLowerCase()) {
        case "backend": return root.backendPrefixFill
        case "electron": return root.electronPrefixFill
        case "wallpaper": return root.wallpaperPrefixFill
        case "frontend": return root.frontendPrefixFill
        default: return "transparent"
        }
    }

    function prefixText() {
        switch (root.prefix.toLowerCase()) {
        case "backend": return root.backendPrefixText
        case "electron": return root.electronPrefixText
        case "wallpaper": return root.wallpaperPrefixText
        case "frontend": return root.frontendPrefixText
        default: return Theme.textColor
        }
    }

    // ============================
    // Main logic
    // ============================
    height: content.implicitHeight + root.paddingY * 2
    width: root.wrapText ? root.viewportWidth : Math.max(root.viewportWidth, root.neededWidth)
    radius: root.rowRadius
    color: root.levelFill(hover.hovered)

    HoverHandler {
        id: hover
    }

    Rectangle {
        width: root.borderWidth
        height: parent.height
        color: root.levelBorder()
    }

    Row {
        id: content

        x: root.contentX
        y: root.paddingY

        Item {
            width: root.lineNoWidth + root.lineNoGap + root.lineNoDividerWidth + root.lineNoGap
            height: lineNo.implicitHeight

            Text {
                id: lineNo

                width: root.lineNoWidth
                horizontalAlignment: Text.AlignRight
                text: root.index + 1
                color: root.lineNoText
                font.family: Theme.fontFamilyMono
                font.pixelSize: root.fontSize
                lineHeight: root.lineHeightRatio
                lineHeightMode: Text.ProportionalHeight
            }

            Rectangle {
                x: root.lineNoWidth + root.lineNoGap
                width: root.lineNoDividerWidth
                height: parent.height
                color: root.lineNoDivider
            }
        }

        Item {
            width: root.timeWidth + root.columnGap
            height: timeText.implicitHeight

            Text {
                id: timeText

                width: root.timeWidth
                text: root.timeOnly !== "" ? root.timeOnly : "N/A"
                color: root.timeText
                font.family: Theme.fontFamilyMono
                font.pixelSize: root.fontSize
                lineHeight: root.lineHeightRatio
                lineHeightMode: Text.ProportionalHeight

                HoverHandler {
                    id: timeHover
                }

                ToolTip.visible: timeHover.hovered && root.dateOnly !== ""
                ToolTip.text: root.dateOnly
            }
        }

        Item {
            width: root.prefixWidth + root.columnGap
            height: prefixBadge.height

            Rectangle {
                id: prefixBadge

                visible: root.prefix !== ""
                width: root.prefixWidth
                height: root.prefixFontSize * root.lineHeightRatio
                radius: root.prefixRadius
                color: root.prefixFill()

                Text {
                    x: root.prefixPaddingX
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.prefix
                    color: root.prefixText()
                    font.family: Theme.fontFamilyMono
                    font.pixelSize: root.prefixFontSize
                    font.bold: true
                }
            }
        }

        Text {
            width: root.wrapText ? Math.max(0, root.viewportWidth - root.fixedColumnsWidth - root.paddingX) : implicitWidth
            text: LogText.render(root.message, root.searchText, root.levelPalette)
            textFormat: Text.RichText
            wrapMode: root.wrapText ? Text.WrapAnywhere : Text.NoWrap
            color: Theme.textColor
            font.family: Theme.fontFamilyMono
            font.pixelSize: root.fontSize
            lineHeight: root.lineHeightRatio
            lineHeightMode: Text.ProportionalHeight
        }
    }
}
