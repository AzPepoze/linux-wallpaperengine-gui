import QtQuick
import QtQuick.Templates as T
import LwpeGui.Controls
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings

Column {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int buttonHeight: 40
    readonly property int buttonRadius: 25
    readonly property int iconSize: 18
    readonly property int contentGap: 8
    readonly property real labelSize: 14
    readonly property real disabledOpacity: 0.5
    readonly property int reasonGap: 8
    readonly property int reasonSize: 12

    // ============================
    // Inputs
    // ============================
    required property var tokens
    required property var screens
    required property var i18n
    required property string wallpaperId
    required property bool isWorkshop
    required property var workshop

    // ============================
    // State
    // ============================
    readonly property bool installed: !root.isWorkshop || root.workshop.stateFor(root.wallpaperId).isDownloaded
    readonly property bool showReason: root.isWorkshop && !root.installed
    readonly property string reasonText: root.showReason ? Strings.tr(root.i18n, "sidebar.workshop.downloadToApply") : ""

    // ============================
    // Helpers
    // ============================
    function applyLabel() {
        const count = root.screens.count
        if (count <= 1)
            return Strings.tr(root.i18n, "sidebar.apply")
        if (root.screens.cloneMode || root.screens.spanMode)
            return Strings.tr(root.i18n, "sidebar.applyAll")
        return Strings.tr(root.i18n, "sidebar.applyTo", {screen: root.screens.selectedScreen})
    }

    function click() {
        applyBtn.click()
    }

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : 0
    spacing: root.reasonGap

    T.Button {
        id: applyBtn

        width: parent.width
        height: root.buttonHeight
        enabled: root.installed
        opacity: enabled ? 1 : root.disabledOpacity
        Behavior on opacity {
            EasedAnimation { duration: Theme.durationBase }
        }
        font.family: Theme.fontFamily
        font.pixelSize: root.labelSize
        font.weight: Font.Bold

        onClicked: root.screens.apply(root.wallpaperId)

        contentItem: Item {
            implicitWidth: row.implicitWidth
            implicitHeight: row.implicitHeight

            Row {
                id: row

                anchors.centerIn: parent
                spacing: root.contentGap

                SidebarIcon {
                    glyph: "desktop_windows"
                    size: root.iconSize
                    iconColor: root.tokens.btnText
                }

                Text {
                    text: root.applyLabel()
                    font: applyBtn.font
                    color: root.tokens.btnText
                }
            }
        }

        background: Rectangle {
            radius: root.buttonRadius
            color: applyBtn.hovered ? root.tokens.btnPrimaryHoverBg : root.tokens.btnPrimaryBg

            Behavior on color {
                EasedColorAnimation { duration: Theme.durationBase }
            }
        }
    }

    Text {
        objectName: "applyReason"

        visible: root.showReason
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: root.reasonText
        font.family: Theme.fontFamily
        font.pixelSize: root.reasonSize
        color: root.tokens.textMuted
    }
}
