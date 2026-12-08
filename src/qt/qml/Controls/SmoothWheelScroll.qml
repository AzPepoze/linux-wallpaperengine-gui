import QtQuick

WheelHandler {
    id: handler

    property Flickable flickable: null
    property real stepPx: 120
    property real glideMs: 70
    property real settlePx: 0.5

    property real _targetY: 0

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
            glide.stop()
            flickable.contentY = handler.clampY(flickable.contentY - event.pixelDelta.y)
        } else {
            const fromY = glide.running ? handler._targetY : flickable.contentY
            handler._targetY = handler.clampY(fromY - event.angleDelta.y / 120 * handler.stepPx)
            glide.start()
        }
        event.accepted = true
    }

    property FrameAnimation _glide: FrameAnimation {
        id: glide

        onTriggered: {
            const remaining = handler._targetY - handler.flickable.contentY
            if (Math.abs(remaining) <= handler.settlePx) {
                handler.flickable.contentY = handler._targetY
                stop()
                return
            }
            const blend = 1 - Math.exp(-frameTime * 1000 / handler.glideMs)
            handler.flickable.contentY += remaining * blend
        }
    }
}
