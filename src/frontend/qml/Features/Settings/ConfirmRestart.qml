import QtQuick
import QtQuick.Dialogs

MessageDialog {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var tr
    property string messageKey: ""

    // ============================
    // Helpers
    // ============================

    signal confirmed()

    function ask() {
        root.text = root.tr(root.messageKey)
        root.open()
    }

    // ============================
    // Main logic
    // ============================

    buttons: MessageDialog.Ok | MessageDialog.Cancel
    onAccepted: {
        root.settings.flush()
        root.confirmed()
    }
}
