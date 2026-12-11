import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

T.TextField {
    id: root

    // ============================
    // Config
    // ============================
    property string type: "text"
    readonly property real fontSize: 15
    readonly property int paddingX: 16
    readonly property int paddingY: 12
    readonly property int focusRingWidth: 4
    readonly property real placeholderOpacity: 0.6
    readonly property int numberPadding: 6

    // ============================
    // Helpers
    // ============================
    function validatorFor(kind) {
        return kind === "number" ? numberValidator : null
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: 200
    implicitHeight: root.fontSize * 1.5 + root.paddingY * 2 + 2
    width: parent ? parent.width : implicitWidth
    leftPadding: root.paddingX
    rightPadding: root.paddingX
    topPadding: root.paddingY
    bottomPadding: root.paddingY
    color: Theme.textColor
    placeholderTextColor: Theme.textMuted
    selectionColor: Theme.btnPrimaryBg
    selectedTextColor: Theme.btnPrimaryText
    font.family: root.type === "number" ? Theme.fontFamilyMono : Theme.fontFamily
    font.pixelSize: root.fontSize
    font.weight: root.type === "number" ? Font.Bold : Font.Medium
    echoMode: root.type === "password" ? TextInput.Password : TextInput.Normal
    inputMethodHints: root.type === "number" ? Qt.ImhFormattedNumbersOnly : Qt.ImhNone
    verticalAlignment: TextInput.AlignVCenter
    selectByMouse: true
    validator: root.validatorFor(root.type)
    clip: false

    DoubleValidator {
        id: numberValidator
    }

    background: Rectangle {
        radius: Theme.radiusLg
        color: root.activeFocus ? Theme.bgSurfaceActive : (root.hovered ? Theme.bgSurfaceHover : Theme.bgSurface)
        border.width: 1
        border.color: root.activeFocus ? Theme.btnPrimaryBg : (root.hovered ? Theme.borderColorHover : Theme.borderColor)

        Rectangle {
            anchors.fill: parent
            anchors.margins: -root.focusRingWidth
            radius: Theme.radiusLg + root.focusRingWidth
            color: "transparent"
            border.width: root.focusRingWidth
            border.color: Theme.focusRingLight
            visible: root.activeFocus
        }
    }

    Text {
        id: placeholder

        x: root.leftPadding
        y: root.topPadding
        width: root.width - root.leftPadding - root.rightPadding
        height: root.height - root.topPadding - root.bottomPadding
        text: root.placeholderText
        font: root.font
        color: root.placeholderTextColor
        verticalAlignment: root.verticalAlignment
        elide: Text.ElideRight
        visible: !root.length && !root.preeditText
    }

    HoverHandler {
        cursorShape: Qt.IBeamCursor
    }
}
