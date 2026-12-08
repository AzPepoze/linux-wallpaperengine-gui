import QtQuick

WheelHandler {
    id: handler

    required property Flickable flickable
    property real stepPx: 120
    property int durationMs: 220

    property real _targetY: 0

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null

    function clampY(y) {
        const minY = flickable.originY - flickable.topMargin
        const maxY = Math.max(minY, flickable.originY + flickable.contentHeight + flickable.bottomMargin - flickable.height)
        return Math.min(Math.max(y, minY), maxY)
    }

    onWheel: (event) => {
        const fromY = scrollAnim.running ? handler._targetY : flickable.contentY
        const usePixels = event.device.type === PointerDevice.TouchPad && event.pixelDelta.y !== 0
        const delta = usePixels ? event.pixelDelta.y : event.angleDelta.y / 120 * handler.stepPx
        handler._targetY = handler.clampY(fromY - delta)
        flickable.cancelFlick()
        if (usePixels) {
            scrollAnim.stop()
            flickable.contentY = handler._targetY
        } else {
            scrollAnim.to = handler._targetY
            scrollAnim.restart()
        }
        event.accepted = true
    }

    property NumberAnimation _anim: NumberAnimation {
        id: scrollAnim

        target: handler.flickable
        property: "contentY"
        duration: handler.durationMs
        easing.type: Easing.OutCubic
    }
}
