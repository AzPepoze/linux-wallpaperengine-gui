pragma ComponentBehavior: Bound

import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int fadeMs: 200
    readonly property int previewSize: 96

    // ============================
    // Inputs
    // ============================
    property string source: ""
    property int radius: Theme.radiusMd
    property int fallbackIconSize: 22
    property string fallbackIcon: ""

    // ============================
    // Main logic
    // ============================
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.bgSurface
    }

    RoundedClip {
        anchors.fill: parent
        radius: root.radius

        AnimatedPreviewImage {
            id: image

            anchors.fill: parent
            source: root.source
            animate: false
            sourceSize.width: root.previewSize
            sourceSize.height: root.previewSize
            opacity: image.status === Image.Ready ? 1 : 0

            Behavior on opacity {
                EasedAnimation {
                    duration: Theme.duration(root.fadeMs)
                }
            }
        }
    }

    Icon {
        anchors.centerIn: parent
        visible: root.source === ""
        name: root.fallbackIcon
        size: root.fallbackIconSize
        color: Theme.textMuted
    }
}
