import QtQuick
import QtQuick.Window
import LwpeGui.Features.Settings

Window {
    width: previewWidth
    height: previewHeight
    visible: true
    color: Qt.rgba(29 / 255, 29 / 255, 29 / 255, 1)

    QtObject {
        id: previewStore

        property var stored: ({})

        signal loaded()
        signal valueChanged(string key, var value)

        function value(key) {
            return stored[key]
        }

        function setValue(key, value) {
            valueChanged(key, value)
        }

        Component.onCompleted: previewStore.loaded()
    }

    SettingsView {
        anchors.fill: parent
        store: previewStore
        i18n: previewI18n
        desktop: previewDesktop
    }
}
