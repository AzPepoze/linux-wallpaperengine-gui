import QtQuick
import Wpe.Theme

AnimatedImage {
    id: root

    playing: !Theme.performanceMode && root.status === AnimatedImage.Ready
}
