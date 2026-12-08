import QtQuick

WheelHandler {
    id: handler

    property Flickable flickable: null
    property real stepPx: 120

    enabled: handler.flickable !== null
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null

    function clampY(y) {
        const minY = flickable.originY - flickable.topMargin
        const maxY = Math.max(minY, flickable.originY + flickable.contentHeight + flickable.bottomMargin - flickable.height)
        return Math.min(Math.max(y, minY), maxY)
    }

    onWheel: (event) => {
        const isTouchpad = event.phase !== Qt.NoScrollPhase && event.pixelDelta.y !== 0
        flickable.cancelFlick()
        if (isTouchpad) {
            flickable.contentY = handler.clampY(flickable.contentY - event.pixelDelta.y)
        } else {
            flickable.contentY = handler.clampY(flickable.contentY - event.angleDelta.y / 120 * handler.stepPx)
        }
        event.accepted = true
    }
}
