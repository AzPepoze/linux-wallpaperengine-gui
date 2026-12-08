import QtQuick
import Wpe.Theme

// Chromium-style wheel scrolling: 120px per notch, ease-in-out cubic-bezier
// (0.42, 0, 0.58, 1) with initial-slope preservation on retarget, duration by
// inverse delta (120px -> 200ms, 480px -> 100ms), velocity-bounded retargets.
// Touchpad pixel deltas stay direct, as in Chromium precise scrolling.
WheelHandler {
    id: handler

    property Flickable flickable: null

    property real _targetY: 0
    property real _fromY: 0
    property real _startMs: 0
    property real _durationMs: 0
    property real _y1: 0

    enabled: handler.flickable !== null
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null

    function clampY(y) {
        const minY = flickable.originY - flickable.topMargin
        const maxY = Math.max(minY, flickable.originY + flickable.contentHeight + flickable.bottomMargin - flickable.height)
        return Math.min(Math.max(y, minY), maxY)
    }

    function easeX(t) {
        const u = 1 - t
        return 3 * u * u * t * 0.42 + 3 * u * t * t * 0.58 + t * t * t
    }

    function easeDX(t) {
        const u = 1 - t
        return 3 * u * u * 0.42 + 6 * u * t * 0.16 + 3 * t * t * 0.42
    }

    function easeY(t) {
        const u = 1 - t
        return 3 * u * u * t * handler._y1 + 3 * u * t * t + t * t * t
    }

    function easeInOut(p) {
        if (p <= 0)
            return 0
        if (p >= 1)
            return 1
        let t = p
        for (let i = 0; i < 8; i++) {
            const dx = handler.easeDX(t)
            if (Math.abs(dx) < 1e-6)
                break
            t -= (handler.easeX(t) - p) / dx
        }
        return handler.easeY(t)
    }

    function positionAt(now) {
        if (handler._durationMs <= 0)
            return handler._targetY
        const p = (now - handler._startMs) / handler._durationMs
        if (p >= 1)
            return handler._targetY
        return handler._fromY + (handler._targetY - handler._fromY) * handler.easeInOut(p)
    }

    function velocityAt(now) {
        const step = 4
        return (handler.positionAt(now + step) - handler.positionAt(now)) / step
    }

    function retarget(newTarget) {
        const now = Date.now()
        const wasRunning = glide.running
        const current = wasRunning ? handler.positionAt(now) : flickable.contentY
        const velocity = wasRunning ? handler.velocityAt(now) : 0
        handler._targetY = handler.clampY(newTarget)
        const dist = handler._targetY - current
        if (Math.abs(dist) < 0.5) {
            glide.stop()
            flickable.contentY = handler._targetY
            return
        }
        let duration = Math.min(12, Math.max(6, 14 - Math.abs(dist) / 60)) / 60 * 1000
        if (wasRunning && Math.abs(velocity) > 1e-6) {
            const bound = Math.abs(dist) / Math.abs(velocity) * 2.5
            if (bound > 0)
                duration = Math.min(duration, bound)
        }
        const slope = wasRunning && Math.abs(dist) > 1e-6 ? velocity * duration / dist : 0
        handler._y1 = Math.max(-2, Math.min(2, 0.42 * slope))
        handler._fromY = current
        handler._durationMs = Math.max(duration, 1)
        handler._startMs = now
        flickable.contentY = current
        glide.start()
    }

    onWheel: (event) => {
        const isTouchpad = event.phase !== Qt.NoScrollPhase && event.pixelDelta.y !== 0
        flickable.cancelFlick()
        if (isTouchpad) {
            const current = glide.running ? handler.positionAt(Date.now()) : flickable.contentY
            glide.stop()
            flickable.contentY = handler.clampY(current - event.pixelDelta.y)
            handler._targetY = flickable.contentY
        } else if (Theme.performanceMode) {
            glide.stop()
            flickable.contentY = handler.clampY(flickable.contentY - event.angleDelta.y)
            handler._targetY = flickable.contentY
        } else {
            const base = glide.running ? handler._targetY : flickable.contentY
            handler.retarget(base - event.angleDelta.y)
        }
        event.accepted = true
    }

    property FrameAnimation _glide: FrameAnimation {
        id: glide

        onTriggered: {
            const p = (Date.now() - handler._startMs) / handler._durationMs
            if (p >= 1) {
                handler.flickable.contentY = handler._targetY
                stop()
                return
            }
            handler.flickable.contentY = handler._fromY + (handler._targetY - handler._fromY) * handler.easeInOut(p)
        }
    }
}
