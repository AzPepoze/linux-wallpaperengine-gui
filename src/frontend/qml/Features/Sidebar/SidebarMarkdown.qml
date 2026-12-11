import QtQuick
import LwpeGui.Theme

Text {
    id: root

    // ============================
    // Config
    // ============================
    readonly property real bodySize: 16
    readonly property real lineHeightRatio: 1.45

    // ============================
    // Inputs
    // ============================
    property string markdown: ""
    required property var tokens
    property real pixelSize: root.bodySize

    // ============================
    // Main logic
    // ============================
    text: root.markdown
    textFormat: Text.MarkdownText
    wrapMode: Text.Wrap
    font.family: Theme.fontFamily
    font.pixelSize: root.pixelSize
    lineHeight: root.lineHeightRatio
    lineHeightMode: Text.ProportionalHeight
    color: root.tokens.text
    linkColor: root.tokens.btnPrimaryBg

    onLinkActivated: (link) => Qt.openUrlExternally(link)
}
