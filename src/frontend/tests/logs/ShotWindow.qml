import QtQuick
import LwpeGui.Features.Logs

Window {
    id: shot

    width: 1200
    height: 800
    visible: true
    color: "#1d1d1d"

    LogsView {
        anchors.fill: parent
        logs: testLogs
        tr: function (key) {
            void I18n.revision
            return I18n.t(key)
        }
    }
}
