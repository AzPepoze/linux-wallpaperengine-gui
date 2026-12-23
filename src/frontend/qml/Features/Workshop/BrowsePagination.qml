import QtQuick
import QtQuick.Layouts
import LwpeGui.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property int currentPage: 0
    property int totalItems: 0
    property int itemsPerPage: 50
    property bool hasMore: false
    property bool isLoading: false
    readonly property int paddingX: 20
    readonly property int paddingY: 12
    readonly property int controlGap: 16
    readonly property int pageInputWidth: 60
    readonly property int pageLabelMinWidth: 40
    readonly property int pageInputPaddingX: 10
    readonly property int pageInputPaddingY: 8
    readonly property int pageInputSize: 16
    readonly property int pageLabelSize: 15
    readonly property real iconSize: 18
    readonly property int borderWidth: 1
    readonly property int cornerRadius: 20
    readonly property int maxPages: Math.ceil(Math.max(root.totalItems, 1) / root.itemsPerPage)

    // ============================
    // State
    // ============================
    signal pageRequested(int pageNumber)

    // ============================
    // Helpers
    // ============================
    function requestPrevious() {
        if (root.currentPage > 0)
            root.pageRequested(root.currentPage - 1)
    }

    function requestNext() {
        if (root.hasMore)
            root.pageRequested(root.currentPage + 1)
    }

    function requestTypedPage(text) {
        const pageNumber = Math.max(0, parseInt(text) - 1)
        if (!isNaN(pageNumber) && pageNumber !== root.currentPage)
            root.pageRequested(pageNumber)
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: pageRow.implicitHeight + root.paddingY * 2
    height: implicitHeight
    color: Theme.bgApp
    border.width: root.borderWidth
    border.color: Theme.borderColor
    radius: root.cornerRadius

    RowLayout {
        id: pageRow

        anchors.centerIn: parent
        spacing: root.controlGap

        Button {
            Layout.alignment: Qt.AlignVCenter
            variant: "secondary"
            enabled: root.currentPage !== 0 && !root.isLoading
            onClicked: root.requestPrevious()

            Icon {
                name: "chevron_left"
                size: root.iconSize
                color: Theme.btnPrimaryText
            }

            Text {
                text: Strings.t("workshop.browse.prev")
                color: Theme.btnPrimaryText
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }
        }

        Input {
            Layout.preferredWidth: root.pageInputWidth
            Layout.alignment: Qt.AlignVCenter
            type: "number"
            text: String(root.currentPage + 1)
            enabled: !root.isLoading
            horizontalAlignment: TextInput.AlignHCenter
            leftPadding: root.pageInputPaddingX
            rightPadding: root.pageInputPaddingX
            topPadding: root.pageInputPaddingY
            bottomPadding: root.pageInputPaddingY
            font.family: Theme.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: root.pageInputSize
            onEditingFinished: root.requestTypedPage(text)
        }

        Text {
            Layout.minimumWidth: root.pageLabelMinWidth
            Layout.alignment: Qt.AlignVCenter
            text: "/ " + root.maxPages
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.pageLabelSize
        }

        Button {
            Layout.alignment: Qt.AlignVCenter
            variant: "secondary"
            enabled: !root.isLoading && root.hasMore
            onClicked: root.requestNext()

            Text {
                text: Strings.t("workshop.browse.next")
                color: Theme.btnPrimaryText
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            Icon {
                name: "chevron_right"
                size: root.iconSize
                color: Theme.btnPrimaryText
            }
        }
    }
}
