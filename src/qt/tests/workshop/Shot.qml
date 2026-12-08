import QtQuick
import Wpe.Features.Workshop
import Wpe.Theme

Rectangle {
    width: 1200
    height: 800
    color: Theme.bgApp

    WorkshopView {
        anchors.fill: parent
        steam: steamService
        model: workshopModel
        i18n: i18nService
    }
}
