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
    // The text is centered; padding here would cut it off in fields shorter than the default height.
    topPadding: 0
    bottomPadding: 0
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

    background: FieldBackground {
        focused: root.activeFocus
        hovered: root.hovered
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
