pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import LwpeGui.Controls
import LwpeGui.Theme
import "../Wallpaper/Strings.js" as Strings

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int panelWidth: 300
    readonly property int panelPaddingRight: 20
    readonly property int panelSpacing: 12
    readonly property int headerPaddingBottom: 8
    readonly property int headerMarginBottom: 4
    readonly property int headerSize: 18
    readonly property int borderWidth: 1
    readonly property int formSpacing: 10
    readonly property int controlSpacing: 8
    readonly property int buttonPaddingX: 12
    readonly property int intervalSpacing: 10
    readonly property real buttonLabelSize: 14
    readonly property real intervalLabelSize: 16
    readonly property int tagPaddingX: 8
    readonly property int tagPaddingY: 4
    readonly property int tagRadius: 4
    readonly property int tagSize: 13
    readonly property int iconSize: 18
    readonly property int selectHeight: 36
    readonly property string modeNone: ""
    readonly property string modeCreate: "create"
    readonly property string modeRename: "rename"

    // ============================
    // Inputs
    // ============================
    required property var i18n
    required property var playlistOptions
    required property string playlistName
    required property string activeName
    required property bool hasActive
    required property bool isRandom
    required property string intervalText

    // ============================
    // Signals
    // ============================
    signal playlistSelected(string name)
    signal createRequested(string name)
    signal renameRequested(string name)
    signal deleteRequested()
    signal intervalEdited(string text)

    // ============================
    // State
    // ============================
    property string mode: root.modeNone
    property string draft: ""

    // ============================
    // Helpers
    // ============================
    function startCreating() {
        root.draft = "";
        root.mode = root.modeCreate;
    }

    function startRenaming() {
        root.draft = root.activeName;
        root.mode = root.modeRename;
    }

    function cancel() {
        root.draft = "";
        root.mode = root.modeNone;
    }

    function submit() {
        const name = root.draft.trim();
        if (!name) {
            return;
        }
        if (root.mode === root.modeCreate) {
            root.createRequested(name);
        } else {
            root.renameRequested(name);
        }
    }

    function label(key) {
        return Strings.tr(root.i18n, key);
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: root.panelWidth + root.panelPaddingRight
    implicitHeight: column.implicitHeight

    Rectangle {
        anchors.right: parent.right
        width: root.borderWidth
        height: parent.height
        color: Theme.borderColor
    }

    Column {
        id: column

        width: root.panelWidth
        spacing: root.panelSpacing

        Column {
            width: parent.width

            Text {
                width: parent.width
                text: root.label("playlist.settings.title")
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.headerSize
                font.weight: Font.DemiBold
            }

            Item {
                width: parent.width
                height: root.headerPaddingBottom
            }

            Rectangle {
                width: parent.width
                height: root.borderWidth
                color: Theme.borderColor
            }

            Item {
                width: parent.width
                height: root.headerMarginBottom
            }
        }

        Column {
            id: form

            width: parent.width
            spacing: root.formSpacing
            visible: root.mode !== root.modeNone

            Input {
                width: parent.width
                placeholderText: root.label("playlist.settings.namePlaceholder")
                text: root.draft
                focus: root.mode !== root.modeNone
                onTextEdited: root.draft = text
                Keys.onReturnPressed: root.submit()
            }

            RowLayout {
                width: parent.width
                spacing: root.controlSpacing

                Button {
                    variant: "primary"
                    onClicked: root.submit()

                    Icon {
                        name: "save"
                        size: root.iconSize
                        color: Theme.btnPrimaryText
                    }
                    Text {
                        text: root.label("playlist.settings.save")
                        color: Theme.btnPrimaryText
                        font.family: Theme.fontFamily
                        font.pixelSize: root.buttonLabelSize
                        font.weight: Font.DemiBold
                    }
                }

                Button {
                    variant: "secondary"
                    onClicked: root.cancel()

                    Icon {
                        name: "close"
                        size: root.iconSize
                        color: Theme.btnPrimaryText
                    }
                    Text {
                        text: root.label("playlist.settings.cancel")
                        color: Theme.btnPrimaryText
                        font.family: Theme.fontFamily
                        font.pixelSize: root.buttonLabelSize
                        font.weight: Font.DemiBold
                    }
                }
            }
        }

        Column {
            width: parent.width
            spacing: root.panelSpacing
            visible: root.mode === root.modeNone

            Select {
                width: parent.width
                height: root.selectHeight
                value: root.playlistName
                options: root.playlistOptions
                onChanged: (value) => root.playlistSelected(value)
            }

            WrapRow {
                width: parent.width
                spacing: root.controlSpacing

                Button {
                    variant: "secondary"
                    leftPadding: root.buttonPaddingX
                    rightPadding: root.buttonPaddingX
                    onClicked: root.startCreating()

                    Icon {
                        name: "add"
                        size: root.iconSize
                        color: Theme.btnPrimaryText
                    }
                    Text {
                        text: root.label("playlist.settings.new")
                        color: Theme.btnPrimaryText
                        font.family: Theme.fontFamily
                        font.pixelSize: root.buttonLabelSize
                        font.weight: Font.DemiBold
                    }
                }

                Button {
                    variant: "secondary"
                    leftPadding: root.buttonPaddingX
                    rightPadding: root.buttonPaddingX
                    visible: root.hasActive
                    onClicked: root.startRenaming()

                    Icon {
                        name: "edit"
                        size: root.iconSize
                        color: Theme.btnPrimaryText
                    }
                    Text {
                        text: root.label("playlist.settings.rename")
                        color: Theme.btnPrimaryText
                        font.family: Theme.fontFamily
                        font.pixelSize: root.buttonLabelSize
                        font.weight: Font.DemiBold
                    }
                }

                Button {
                    id: deleteButton

                    variant: "danger"
                    leftPadding: root.buttonPaddingX
                    rightPadding: root.buttonPaddingX
                    visible: root.hasActive
                    onClicked: root.deleteRequested()

                    Icon {
                        name: "delete"
                        size: root.iconSize
                        color: deleteButton.labelColor
                    }
                    Text {
                        text: root.label("playlist.settings.delete")
                        color: deleteButton.labelColor
                        font.family: Theme.fontFamily
                        font.pixelSize: root.buttonLabelSize
                        font.weight: Font.DemiBold
                    }
                }

                Rectangle {
                    visible: root.isRandom && !root.hasActive
                    implicitWidth: tagLabel.implicitWidth + 2 * root.tagPaddingX
                    implicitHeight: tagLabel.implicitHeight + 2 * root.tagPaddingY
                    radius: root.tagRadius
                    color: Theme.bgPrimaryTranslucent

                    Text {
                        id: tagLabel

                        anchors.centerIn: parent
                        text: root.label("playlist.settings.dynamicPlaylist")
                        color: Theme.btnPrimaryBg
                        font.family: Theme.fontFamily
                        font.pixelSize: root.tagSize
                        font.weight: Font.DemiBold
                    }
                }
            }

            RowLayout {
                width: parent.width
                visible: root.hasActive || root.isRandom
                spacing: root.intervalSpacing

                Text {
                    text: root.label("playlist.settings.interval")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: root.intervalLabelSize
                }

                Input {
                    Layout.fillWidth: true
                    type: "number"
                    text: root.intervalText
                    validator: DoubleValidator {
                        bottom: 0
                    }
                    onTextEdited: root.intervalEdited(text)
                }
            }
        }
    }
}
