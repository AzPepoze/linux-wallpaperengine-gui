import QtQuick
import LwpeGui.Theme

// Ports Chromium cc/animation/scroll_offset_animation_curve.cc UpdateTarget:
// ease-in-out cubic-bezier (0.42, 0, 0.58, 1), inverse-delta duration
// (120px -> 12 frames, 480px -> 6 frames), signed velocity bound, and
// initial-slope preservation on retarget. TouchPad pixel deltas stay direct;
// Mouse wheel deltas smooth-scroll (incl. pixelDelta-only mice). Horizontal
// mode applies the same vertical-wheel deltas to contentX.
WheelHandler {
    id: handler

    property Flickable flickable: null
    property int orientation: Qt.Vertical
    property real wheelScale: Theme.wheelScale
    // For a list inside a scrolling page: the page scrolls when the list cannot.
    property bool passWhenStuck: false

    signal scrollStarted()

    readonly property bool _horizontal: handler.orientation === Qt.Horizontal
    readonly property real _epsilon: 0.01
    readonly property real _notchDelta: 120

    property real _target: 0
    property real _from: 0
    property real _startMs: 0
    property real _durationMs: 0
    property real _y1: 0

    enabled: handler.flickable !== null
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null
    parent: handler.flickable

    function pos() {
        return handler._horizontal ? handler.flickable.contentX : handler.flickable.contentY
    }

    function setPos(value) {
        if (handler._horizontal)
            handler.flickable.contentX = value
        else
            handler.flickable.contentY = value
    }

    function clampPos(value) {
        if (handler._horizontal) {
            const minX = handler.flickable.originX - handler.flickable.leftMargin
            const maxX = Math.max(minX, handler.flickable.originX + handler.flickable.contentWidth + handler.flickable.rightMargin - handler.flickable.width)
            return Math.min(Math.max(value, minX), maxX)
        }
        const minY = flickable.originY - flickable.topMargin
        const maxY = Math.max(minY, flickable.originY + flickable.contentHeight + flickable.bottomMargin - flickable.height)
        return Math.min(Math.max(value, minY), maxY)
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

    function easeDY(t) {
        const u = 1 - t
        return 3 * u * u * handler._y1 + 6 * u * t * (1 - handler._y1)
    }

    function solveT(p) {
        let t = p
        for (let i = 0; i < 8; i++) {
            const dx = handler.easeDX(t)
            if (Math.abs(dx) < 1e-6)
                break
            t -= (handler.easeX(t) - p) / dx
        }
        return t
    }

    function easeInOut(p) {
        if (p <= 0)
            return 0
        if (p >= 1)
            return 1
        return handler.easeY(handler.solveT(p))
    }

    function positionAt(now) {
        if (handler._durationMs <= 0)
            return handler._target
        const p = (now - handler._startMs) / handler._durationMs
        if (p >= 1)
            return handler._target
        if (p <= 0)
            return handler._from
        return handler._from + (handler._target - handler._from) * handler.easeInOut(p)
    }

    function velocityAt(now) {
        if (handler._durationMs <= 0)
            return 0
        const p = Math.min(1, Math.max(0, (now - handler._startMs) / handler._durationMs))
        const t = handler.solveT(p)
        const dx = handler.easeDX(t)
        if (Math.abs(dx) < 1e-6)
            return 0
        const slope = handler.easeDY(t) / dx
        return slope * ((handler._target - handler._from) / (handler._durationMs / 1000))
    }

    function inverseDeltaDurationMs(dist) {
        return Math.min(12, Math.max(6, 14 - Math.abs(dist) / 60)) * 1000 / 60
    }

    function startSegment(from, target, durationMs, y1, now) {
        handler._from = from
        handler._target = target
        handler._durationMs = durationMs
        handler._y1 = y1
        handler._startMs = now
        handler.setPos(from)
        glide.start()
    }

    function retarget(newTarget) {
        const now = Date.now()
        const wasRunning = glide.running
        const target = handler.clampPos(newTarget)
        if (wasRunning && Math.abs(target - handler._target) < handler._epsilon) {
            handler._target = target
            return
        }
        const current = wasRunning ? handler.positionAt(now) : handler.pos()
        const dist = target - current
        if (Math.abs(dist) < handler._epsilon) {
            glide.stop()
            handler._from = target
            handler._target = target
            handler._durationMs = 0
            handler._y1 = 0
            handler.setPos(target)
            return
        }
        if (!wasRunning || handler._durationMs <= 0) {
            handler.startSegment(current, target, handler.inverseDeltaDurationMs(dist), 0, now)
            return
        }
        const velocity = handler.velocityAt(now)
        let durationMs = handler.inverseDeltaDurationMs(dist)
        if (Math.abs(velocity) >= handler._epsilon) {
            const boundSec = (dist / velocity) * 2.5
            if (boundSec >= 0)
                durationMs = Math.min(durationMs, boundSec * 1000)
        }
        if (durationMs / 1000 < handler._epsilon) {
            glide.stop()
            handler._from = target
            handler._target = target
            handler._durationMs = 0
            handler.setPos(target)
            return
        }
        let slope = velocity * ((durationMs / 1000) / dist)
        slope = Math.max(-1000, Math.min(1000, slope))
        handler.startSegment(current, target, durationMs, 0.42 * slope, now)
    }

    function isNotchEvent(event) {
        return event.angleDelta.y !== 0 && event.angleDelta.y % handler._notchDelta === 0
    }

    // Wayland seats can report a mouse as a touchpad, so go by the event: touchpad gestures carry a scroll phase, wheel notches never do.
    function isTouchpadEvent(event) {
        if (handler.isNotchEvent(event) && event.phase === Qt.NoScrollPhase)
            return false
        return event.phase !== Qt.NoScrollPhase && event.pixelDelta.y !== 0
    }

    // WheelHandler.blocking keeps the event from the page behind, so hand it over directly.
    function forwardToPage(event) {
        let item = handler.flickable.parent
        while (item && typeof item.forwardWheel !== "function")
            item = item.parent
        if (item)
            item.forwardWheel(event)
    }

    function isStuck(event) {
        if (glide.running)
            return false
        const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y
        return Math.abs(handler.clampPos(handler.pos() - delta) - handler.pos()) < handler._epsilon
    }

    readonly property LoggingCategory wheelLog: LoggingCategory {
        name: "lwpe_gui.scroll.wheel"
        defaultLogLevel: LoggingCategory.Warning
    }

    function handleWheel(event) {
        handler.scrollStarted()
        const isTouchpad = handler.isTouchpadEvent(event)
        console.debug(handler.wheelLog, "angle", event.angleDelta.y, "pixel", event.pixelDelta.y, "phase", event.phase, "device", event.device ? event.device.type : -1, "touchpad", isTouchpad, "scale", handler.wheelScale)
        handler.flickable.cancelFlick()
        if (isTouchpad) {
            const current = glide.running ? handler.positionAt(Date.now()) : handler.pos()
            glide.stop()
            handler.setPos(handler.clampPos(current - event.pixelDelta.y))
            handler._target = handler.pos()
        } else if (Theme.performanceMode) {
            glide.stop()
            handler.setPos(handler.clampPos(handler.pos() - event.angleDelta.y * handler.wheelScale))
            handler._target = handler.pos()
        } else {
            const base = glide.running ? handler._target : handler.pos()
            const delta = event.angleDelta.y !== 0 ? event.angleDelta.y * handler.wheelScale : event.pixelDelta.y
            handler.retarget(base - delta)
        }
        event.accepted = true
    }

    onWheel: (event) => {
        if (handler.passWhenStuck && handler.isStuck(event)) {
            handler.forwardToPage(event)
            return
        }
        handler.handleWheel(event)
    }

    property FrameAnimation _glide: FrameAnimation {
        id: glide

        onTriggered: {
            const p = (Date.now() - handler._startMs) / handler._durationMs
            if (p >= 1) {
                handler.setPos(handler._target)
                stop()
                return
            }
            handler.setPos(handler._from + (handler._target - handler._from) * handler.easeInOut(p))
        }
    }
}
