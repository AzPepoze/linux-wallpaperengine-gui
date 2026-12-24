import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property alias placeholderText: area.placeholderText
    readonly property real fontSize: 15
    readonly property int paddingX: 16
    readonly property int paddingY: 12
    readonly property int minLines: 3
    readonly property int maxLines: 8
    readonly property int scrollBarMargin: 4
    readonly property real lineHeight: metrics.lineSpacing

    FontMetrics {
        id: metrics

        font.family: Theme.fontFamily
        font.pixelSize: root.fontSize
        font.weight: Font.Medium
    }

    // ============================
    // State
    // ============================
    property alias text: area.text

    signal editingFinished()

    // ============================
    // Helpers
    // ============================
    function boundedTextHeight(textHeight) {
        const minHeight = root.minLines * root.lineHeight
        const maxHeight = root.maxLines * root.lineHeight
        return Math.min(Math.max(textHeight, minHeight), maxHeight)
    }

    function showCursor() {
        if (!area.activeFocus)
            return
        const cursorTop = area.cursorRectangle.y - root.paddingY
        const cursorBottom = area.cursorRectangle.y + area.cursorRectangle.height + root.paddingY
        if (cursorTop < flick.contentY)
            flick.contentY = Math.max(0, cursorTop)
        else if (cursorBottom > flick.contentY + flick.height)
            flick.contentY = cursorBottom - flick.height
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: 200
    implicitHeight: root.boundedTextHeight(area.contentHeight) + root.paddingY * 2
    Behavior on implicitHeight {
        EasedAnimation { duration: Theme.durationBase }
    }
    height: root.implicitHeight
    width: parent ? parent.width : implicitWidth

    FieldBackground {
        anchors.fill: parent
        focused: area.activeFocus
        hovered: hover.hovered
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentWidth: width
        contentHeight: area.height
        boundsBehavior: Flickable.StopAtBounds
        interactive: area.activeFocus && contentHeight > height
        clip: true
        onHeightChanged: root.showCursor()
        onContentHeightChanged: root.showCursor()

        T.TextArea {
            id: area

            width: flick.width
            height: Math.max(area.contentHeight + root.paddingY * 2, flick.height)
            wrapMode: TextEdit.Wrap
            leftPadding: root.paddingX
            rightPadding: root.paddingX
            topPadding: root.paddingY
            bottomPadding: root.paddingY
            color: Theme.textColor
            placeholderTextColor: Theme.textMuted
            selectionColor: Theme.btnPrimaryBg
            selectedTextColor: Theme.btnPrimaryText
            font.family: Theme.fontFamily
            font.pixelSize: root.fontSize
            font.weight: Font.Medium
            background: null
            selectByMouse: true
            Keys.onPressed: (event) => {
                const isEnter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                if (!isEnter || (event.modifiers & Qt.ShiftModifier))
                    return
                event.accepted = true
                area.focus = false
            }
            onActiveFocusChanged: {
                if (!area.activeFocus)
                    root.editingFinished()
            }
            onCursorRectangleChanged: root.showCursor()
            onTextChanged: {
                if (!area.activeFocus)
                    flick.contentY = 0
            }
        }
    }

    AppScrollBar {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: root.scrollBarMargin
        flickable: flick
    }

    Text {
        x: root.paddingX
        y: root.paddingY
        width: root.width - root.paddingX * 2
        text: root.placeholderText
        font: area.font
        color: Theme.textMuted
        wrapMode: Text.Wrap
        visible: !area.length
    }

    HoverHandler {
        id: hover

        cursorShape: Qt.IBeamCursor
    }
}
