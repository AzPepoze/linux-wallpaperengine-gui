import QtQuick
import QtTest
import LwpeGui.Controls

TestCase {
    id: suite

    name: "EdgeFadeMask"
    width: 200
    height: 120
    when: windowShown
    visible: true

    readonly property color background: "#336699"
    readonly property color content: "#cc4411"
    readonly property int fadeTop: 40
    readonly property real fadeBottom: 0.1

    Item {
        id: stage

        anchors.fill: parent
        Rectangle { anchors.fill: parent; color: suite.background }
        Rectangle {
            id: source
            anchors.fill: parent
            color: suite.content
        }
        EdgeFadeMask {
            id: fade
            anchors.fill: source
            source: source
            fadeTopPx: suite.fadeTop
            fadeBottomRatio: suite.fadeBottom
        }
    }

    function grabPixels() {
        waitForRendering(stage)
        wait(100)
        return grabImage(stage)
    }

    function channelDelta(a, b) {
        return Math.max(Math.abs(Math.round(a.r * 255) - Math.round(b.r * 255)), Math.abs(Math.round(a.g * 255) - Math.round(b.g * 255)), Math.abs(Math.round(a.b * 255) - Math.round(b.b * 255)))
    }

    function test_masks_scroll_edges_to_background() {
        if (GraphicsInfo.api === GraphicsInfo.Software)
            skip("the software renderer cannot draw shader effects; run on a GPU to check the mask pixels")
        fade.maskEnabled = true
        const on = grabPixels()
        const top = on.pixel(100, 0)
        verify(channelDelta(top, suite.background) <= 2, "top row should equal the background: " + top)

        const middleOn = on.pixel(100, 60)
        const middleOff = grabAfterDisable().pixel(100, 60)
        verify(channelDelta(middleOn, middleOff) <= 2, "middle band changed: " + middleOn + " vs " + middleOff)

        const half = on.pixel(100, suite.fadeTop / 2)
        verify(channelDelta(half, suite.background) > 2, "top ramp should not equal the background")
        verify(channelDelta(half, suite.content) > 2, "top ramp should not equal the content")
        verify(half.r > suite.background.r && half.r < suite.content.r, "top ramp should sit between background and content")
    }

    function grabAfterDisable() {
        fade.maskEnabled = false
        const off = grabPixels()
        verify(source.layer.enabled === false, "disabled mask must not layer the source")
        verify(source.layer.effect === null, "disabled mask must not attach an effect")
        return off
    }

    function test_disabled_mask_has_no_layer_or_effect() {
        fade.maskEnabled = true
        grabPixels()
        compare(source.layer.enabled, true)
        verify(source.layer.effect !== null)
        fade.maskEnabled = false
        waitForRendering(stage)
        compare(source.layer.enabled, false)
        verify(source.layer.effect === null, "disabled mask must remove the effect item")
        const off = grabPixels()
        verify(channelDelta(off.pixel(100, 0), suite.content) <= 2)
        verify(channelDelta(off.pixel(100, 60), suite.content) <= 2)
    }
}
