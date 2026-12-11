import QtQuick
import LwpeGui.Features.Workshop
import LwpeGui.Theme

Rectangle {
    width: 1200
    height: 800
    color: Theme.bgApp

    WorkshopView {
        id: workshopView

        anchors.fill: parent
        steam: steamService
        model: workshopModel
        i18n: i18nService
        Component.onCompleted: controller.viewMode = shotViewMode
    }
}
