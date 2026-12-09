import QtQuick
import QtTest
import Wpe.Controls
import Wpe.Preview

TestCase {
    id: suite

    name: "PreviewItem"
    width: 320
    height: 240
    when: windowShown
    visible: true

    readonly property int cardCount: 30
    readonly property int activeCount: 3
    readonly property int frameCount: 40
    readonly property int frameSizePx: 256
    readonly property int frameMs: 20
    readonly property int playOnceLoops: -1
    readonly property int standalonePreviews: 3
    readonly property int gridCards: 60
    readonly property int gridColumns: 3
    readonly property int gridVisibleRows: 3

    Item {
        id: stage

        width: 320
        height: 240

        PreviewItem {
            id: looping

            x: 0
            y: 0
            width: 128
            height: 128
            stripSource: stripUrl
            stripFrameWidth: suite.frameSizePx
            stripFrameHeight: suite.frameSizePx
            stripFrameCount: suite.frameCount
            stripFrameDurationMs: suite.frameMs
            active: true
        }

        PreviewItem {
            id: once

            x: 128
            y: 0
            width: 128
            height: 128
            stripSource: stripUrl
            stripFrameWidth: suite.frameSizePx
            stripFrameHeight: suite.frameSizePx
            stripFrameCount: suite.frameCount
            stripFrameDurationMs: suite.frameMs
            stripLoops: suite.playOnceLoops
            active: true
        }

        AnimatedPreviewImage {
            id: preview

            x: 0
            y: 128
            width: 128
            height: 112
            source: ""
            stripSource: stripUrl
            stripFrameWidth: suite.frameSizePx
            stripFrameHeight: suite.frameSizePx
            stripFrameCount: suite.frameCount
            stripFrameDurationMs: suite.frameMs
            animate: true
        }

        Repeater {
            id: cards

            model: suite.cardCount

            PreviewItem {
                required property int index

                x: 128 + (index % 6) * 1
                y: 128
                width: 16
                height: 16
                stripSource: stripUrl
                stripFrameWidth: suite.frameSizePx
                stripFrameHeight: suite.frameSizePx
                stripFrameCount: suite.frameCount
                stripFrameDurationMs: suite.frameMs
                active: index < suite.activeCount
            }
        }
        GridView {
            id: grid

            x: 0
            y: 0
            z: 10
            width: 300
            height: 250
            cellWidth: 100
            cellHeight: 100
            cacheBuffer: 300
            clip: true
            model: suite.gridCards

            delegate: PreviewItem {
                required property int index

                width: 100
                height: 100
                stripSource: stripUrl
                stripFrameWidth: suite.frameSizePx
                stripFrameHeight: suite.frameSizePx
                stripFrameCount: suite.frameCount
                stripFrameDurationMs: suite.frameMs
                active: true
            }
        }
    }

    function test_wideStripDecodesAndPlays() {
        tryCompare(looping, "ready", true, 5000)
        compare(looping.frameCount, frameCount)
        tryVerify(function () { return looping.currentFrame > 0 }, 3000)
        verify(looping.playing)
    }

    function test_playOnceStopsOnLastFrame() {
        tryCompare(once, "ready", true, 5000)
        tryCompare(once, "playing", false, 5000)
        compare(once.currentFrame, frameCount - 1)
    }

    function test_animatedPreviewUsesStrip() {
        tryCompare(preview, "stripReady", true, 5000)
        compare(preview.status, Image.Ready)
        compare(preview.frameCount, frameCount)
        tryCompare(preview, "playing", true, 3000)
    }

    function test_onlyActiveCardsTick() {
        tryVerify(function () {
            for (let i = 0; i < cardCount; ++i) {
                if (i < activeCount && !cards.itemAt(i).ready) return false
            }
            return true
        }, 5000)
        let playing = 0
        for (let i = 0; i < cardCount; ++i) {
            if (cards.itemAt(i).playing) playing++
        }
        compare(playing, activeCount)
    }

    function inViewport(card) {
        const origin = card.mapToItem(grid, 0, 0)
        return origin.x + card.width > 0 && origin.x < grid.width && origin.y + card.height > 0 && origin.y < grid.height
    }

    function gridPlayingCount() {
        let count = 0
        for (let i = 0; i < gridCards; ++i) {
            const card = grid.itemAtIndex(i)
            if (card && card.playing) count++
        }
        return count
    }

    function gridMatchesViewport() {
        for (let i = 0; i < gridCards; ++i) {
            const card = grid.itemAtIndex(i)
            const expected = card !== null && inViewport(card)
            if (card === null) continue
            if (card.playing !== expected) return false
        }
        return true
    }

    function test_gridPlaysOnlyCardsInViewport() {
        tryVerify(function () { return gridMatchesViewport() }, 5000)
        compare(gridPlayingCount(), gridColumns * gridVisibleRows)
    }

    function test_gridFollowsScrolling() {
        tryVerify(function () { return gridMatchesViewport() }, 5000)
        grid.contentY = 600
        tryVerify(function () { return gridMatchesViewport() }, 5000)
        compare(gridPlayingCount(), gridColumns * gridVisibleRows)
        grid.contentY = 0
        tryVerify(function () { return gridMatchesViewport() }, 5000)
        compare(gridPlayingCount(), gridColumns * gridVisibleRows)
    }
}
