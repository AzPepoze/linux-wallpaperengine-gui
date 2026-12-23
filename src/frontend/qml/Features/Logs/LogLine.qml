import QtQuick
import QtQuick.Controls
import LwpeGui.Controls
import LwpeGui.Theme
import "LogText.js" as LogText

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property bool wrapText: true
    property string searchText: ""
    property real viewportWidth: 0
    property int selectionStartRow: -1
    property int selectionStartPos: 0
    property int selectionEndRow: -1
    property int selectionEndPos: 0

    required property int index
    required property string timeOnly
    required property string dateOnly
    required property string category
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
    readonly property int prefixFontSize: 11
    readonly property real lineHeightRatio: 1.5
    readonly property int lineHeightPercent: Math.round(root.lineHeightRatio * 100)
    readonly property real lineBox: root.fontSize * root.lineHeightRatio
    readonly property real lineExtra: Math.max(0, root.lineBox - metrics.height)
    readonly property int prefixRadius: 3
    readonly property int prefixPaddingX: 6
    readonly property color lineNoText: Qt.rgba(1, 1, 1, 0.5)
    readonly property color lineNoDivider: Qt.rgba(1, 1, 1, 0.15)
    readonly property color timeText: Qt.rgba(1, 1, 1, 0.7)
    readonly property color hoverFill: Qt.rgba(1, 1, 1, 0.04)
    readonly property color selectionFill: Theme.textColor
    readonly property color successHoverFill: Qt.rgba(1, 1, 1, 0.03)
    readonly property color errorFill: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.06)
    readonly property color errorHoverFill: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.1)
    readonly property color warningFill: Qt.rgba(1, 193 / 255, 7 / 255, 0.06)
    readonly property color warningHoverFill: Qt.rgba(1, 193 / 255, 7 / 255, 0.1)
    readonly property var levelPalette: ({
        error: Theme.errorColor,
        warning: Theme.mix(Theme.warnBg, Theme.colorWhite, 0.2),
        success: Theme.mix(Theme.successBg, Theme.colorWhite, 0.3),
        highlight: Qt.rgba(1, 235 / 255, 59 / 255, 0.3),
        highlightText: Theme.colorWhite
    })
    readonly property real contentX: borderWidth + paddingX
    readonly property real fixedColumnsWidth: lineNoWidth + lineNoDividerWidth + lineNoGap
        + timeWidth + columnGap + prefixWidth + columnGap
    readonly property real neededWidth: contentX + content.implicitWidth + paddingX
    readonly property alias messageEdit: messageText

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

    function badgeFill() {
        return LogText.badgeFill(root.category)
    }

    function messageHtml() {
        const html = LogText.render(root.message, root.searchText, root.levelPalette)
        return '<div style="line-height:' + root.lineHeightPercent + '%">' + html + '</div>'
    }

    function updateSelection() {
        if (root.index < root.selectionStartRow || root.index > root.selectionEndRow) {
            messageText.deselect()
            return
        }
        const from = root.index === root.selectionStartRow ? root.selectionStartPos : 0
        const to = root.index === root.selectionEndRow ? root.selectionEndPos : messageText.length
        messageText.select(from, to)
    }

    function badgeText() {
        return LogText.badgeTextColor(root.category)
    }

    // ============================
    // Main logic
    // ============================
    height: content.implicitHeight + root.paddingY * 2
    width: root.wrapText ? root.viewportWidth : Math.max(root.viewportWidth, root.neededWidth)
    radius: root.rowRadius
    color: root.levelFill(hover.hovered)

    Component.onCompleted: root.updateSelection()
    onSelectionStartRowChanged: root.updateSelection()
    onSelectionStartPosChanged: root.updateSelection()
    onSelectionEndRowChanged: root.updateSelection()
    onSelectionEndPosChanged: root.updateSelection()
    onIndexChanged: root.updateSelection()

    Behavior on color {
        EasedColorAnimation {
            duration: Theme.duration(100)
        }
    }

    FontMetrics {
        id: metrics

        font.family: Theme.fontFamilyMono
        font.pixelSize: root.fontSize
    }

    HoverHandler {
        id: hover
    }

    Rectangle {
        width: root.borderWidth
        height: parent.height
        color: root.levelBorder()

        Behavior on color {
            EasedColorAnimation {
                duration: Theme.duration(100)
            }
        }
    }

    Row {
        id: content

        x: root.contentX
        y: root.paddingY + root.lineExtra / 2

        Item {
            width: root.lineNoWidth + root.lineNoDividerWidth + root.lineNoGap
            height: lineNo.implicitHeight

            Text {
                id: lineNo

                width: root.lineNoWidth - root.paddingX - root.lineNoDividerWidth
                horizontalAlignment: Text.AlignRight
                text: root.index + 1
                color: root.lineNoText
                font.family: Theme.fontFamilyMono
                font.pixelSize: root.fontSize
                lineHeight: root.lineHeightRatio
                lineHeightMode: Text.ProportionalHeight
            }

            Rectangle {
                x: root.lineNoWidth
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
            height: metrics.height

            Rectangle {
                id: prefixBadge

                objectName: "logBadge"
                visible: root.category !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: root.prefixWidth
                height: root.prefixFontSize * root.lineHeightRatio
                radius: root.prefixRadius
                color: root.badgeFill()

                Text {
                    objectName: "logBadgeText"

                    x: root.prefixPaddingX
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.category
                    color: root.badgeText()
                    font.family: Theme.fontFamilyMono
                    font.pixelSize: root.prefixFontSize
                    font.bold: true
                }
            }
        }

        TextEdit {
            id: messageText

            width: root.wrapText ? Math.max(0, root.viewportWidth - root.fixedColumnsWidth - root.contentX - root.paddingX) : implicitWidth
            text: root.messageHtml()
            textFormat: TextEdit.RichText
            readOnly: true
            selectByMouse: false
            activeFocusOnPress: false
            selectionColor: root.selectionFill
            selectedTextColor: Theme.textInverse
            wrapMode: root.wrapText ? TextEdit.WrapAnywhere : TextEdit.NoWrap
            color: Theme.textColor
            font.family: Theme.fontFamilyMono
            font.pixelSize: root.fontSize
            onTextChanged: root.updateSelection()
        }
    }
}
