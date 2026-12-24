import QtQuick
import QtQuick.Layouts
import LwpeGui.Theme
import LwpeGui.Controls

Rectangle {
    id: root

    // ============================
    // Config
    // ============================

    required property var tr
    required property var cells
    readonly property int columns: 2
    readonly property int cellPaddingX: 14
    readonly property int cellPaddingY: 10
    readonly property real textSize: 13.6

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    height: grid.implicitHeight
    radius: Theme.radiusMd
    color: "transparent"
    border.width: 1
    border.color: Theme.borderColor
    clip: true

    GridLayout {
        id: grid

        width: parent.width
        columns: root.columns
        columnSpacing: 0
        rowSpacing: 0

        Repeater {
            model: root.cells

            Item {
                id: cell

                required property var modelData
                required property int index

                readonly property bool isCode: modelData.code !== undefined
                readonly property bool lastRow: index >= root.cells.length - root.columns
                readonly property real contentWidth: isCode ? codeLabel.implicitWidth : textLabel.implicitWidth
                readonly property real contentHeight: isCode ? codeLabel.implicitHeight : textLabel.implicitHeight

                Layout.fillWidth: true
                Layout.preferredWidth: grid.width / root.columns
                implicitWidth: contentWidth + root.cellPaddingX * 2
                implicitHeight: contentHeight + root.cellPaddingY * 2

                CopyableCode {
                    id: codeLabel

                    visible: cell.isCode
                    x: root.cellPaddingX
                    y: root.cellPaddingY
                    code: cell.modelData.code ?? ""
                }

                Text {
                    id: textLabel

                    visible: !cell.isCode
                    x: root.cellPaddingX
                    y: root.cellPaddingY
                    width: Math.max(0, cell.width - root.cellPaddingX * 2)
                    wrapMode: Text.WordWrap
                    text: root.tr(cell.modelData.key)
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.textSize
                    font.weight: cell.modelData.header === true ? Font.DemiBold : Font.Normal
                }

                Rectangle {
                    visible: !cell.lastRow
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.borderColor
                }
            }
        }
    }
}
