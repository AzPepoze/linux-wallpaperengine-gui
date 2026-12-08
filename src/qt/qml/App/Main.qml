import QtQuick
import QtQuick.Window
import Wpe.App

// qmllint disable unqualified

Window {
    id: root

    width: 960
    height: 640
    visible: true
    title: tr("settings.title")

    function tr(key) {
        void I18n.revision;
        return I18n.t(key);
    }

    Text {
        anchors.centerIn: parent
        text: root.tr("settings.title")
    }
}
