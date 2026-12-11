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
    readonly property int barPaddingTop: 10
    readonly property int barPaddingBottom: 12
    readonly property int barSpacing: 10
    readonly property int labelSize: 14
    readonly property int selectWidth: 140
    readonly property int selectHeight: 36
    readonly property string modeIndividual: "individual"
    readonly property string modeClone: "clone"
    readonly property string modeSpan: "span"

    // ============================
    // Inputs
    // ============================
    required property var i18n
    required property var screens
    property string wallpaperId: ""

    // ============================
    // Helpers
    // ============================
    function currentMode() {
        if (root.screens.spanMode) {
            return root.modeSpan;
        }
        return root.screens.cloneMode ? root.modeClone : root.modeIndividual;
    }

    function modeOptions() {
        return [
            {value: root.modeIndividual, label: Strings.tr(root.i18n, "wallpaper.toolbar.individualMode")},
            {value: root.modeClone, label: Strings.tr(root.i18n, "wallpaper.toolbar.cloneMode")},
            {value: root.modeSpan, label: Strings.tr(root.i18n, "wallpaper.toolbar.spanMode")}
        ];
    }

    function setMode(mode) {
        const target = root.wallpaperId || null;
        const wantClone = mode === root.modeClone;
        const wantSpan = mode === root.modeSpan;
        if (!wantClone && root.screens.cloneMode) {
            root.screens.toggleCloneMode(false, target);
        }
        if (!wantSpan && root.screens.spanMode) {
            root.screens.toggleSpanMode(false, target);
        }
        if (wantClone && !root.screens.cloneMode) {
            root.screens.toggleCloneMode(true, target);
        }
        if (wantSpan && !root.screens.spanMode) {
            root.screens.toggleSpanMode(true, target);
        }
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: root.barPaddingTop + row.implicitHeight + root.barPaddingBottom

    RowLayout {
        id: row

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: root.barPaddingTop
        spacing: root.barSpacing

        Text {
            Layout.alignment: Qt.AlignVCenter
            text: Strings.tr(root.i18n, "wallpaper.toolbar.display")
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.labelSize
            font.weight: Font.DemiBold
        }

        Select {
            Layout.preferredWidth: root.selectWidth
            Layout.preferredHeight: root.selectHeight
            value: root.currentMode()
            options: root.modeOptions()
            onChanged: (value) => root.setMode(value)
        }
    }
}
