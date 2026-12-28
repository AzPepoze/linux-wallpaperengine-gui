import QtQuick
import "SettingsSchema.js" as Schema

Item {
    id: root

    // ============================
    // Config
    // ============================

    required property var store
    required property var i18n
    required property var desktop
    property string appVersion: "..."
    property var detectedPaths: Schema.emptyDetectedPaths
    property var engineOptionGroups: []
    property var engineSettingGroups: []

    // ============================
    // Helpers
    // ============================

    signal actionRequested(string action, var payload)

    function tr(key, params) {
        void root.i18n.revision
        return root.i18n.t(key, params ?? {})
    }

    // ============================
    // Main logic
    // ============================

    Settings {
        anchors.fill: parent
        anchors.margins: Schema.pageMargin
        store: root.store
        i18n: root.i18n
        tr: root.tr
        desktop: root.desktop
        appVersion: root.appVersion
        detectedPaths: root.detectedPaths
        engineOptionGroups: root.engineOptionGroups
        engineSettingGroups: root.engineSettingGroups
        onActionRequested: (action, payload) => root.actionRequested(action, payload)
    }
}
