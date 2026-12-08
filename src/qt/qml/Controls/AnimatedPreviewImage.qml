import QtQuick
import Wpe.Theme

AnimatedImage {
    id: root

    property bool animate: true
    property bool scrolling: false

    playing: root.animate && !root.scrolling && !Theme.performanceMode && root.status === AnimatedImage.Ready
}
