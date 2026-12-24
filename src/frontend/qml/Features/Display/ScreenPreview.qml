import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int previewSize: 150
    readonly property int placeholderLabelSize: 13
    readonly property int placeholderPadding: 8
    readonly property int fadeMs: 300
    readonly property var fadeCurve: [0.25, 1, 0.5, 1, 1, 1]

    // ============================
    // Inputs
    // ============================
    property string src: ""
    property string placeholder: ""

    // ============================
    // Helpers
    // ============================
    function showSource(animate) {
        if (root.src === over.source) {
            return;
        }
        under.source = over.source;
        over.source = root.src;
        over.opacity = 0;
        if (animate) {
            fadeIn.restart();
        } else {
            over.opacity = 1;
        }
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: root.previewSize
    implicitHeight: root.previewSize
    onSrcChanged: root.showSource(true)
    Component.onCompleted: root.showSource(false)

    Rectangle {
        id: frame

        anchors.fill: parent
        radius: Theme.radiusSm
        color: Theme.previewPlaceholderBg
        clip: true

        LoadingSkeleton {
            objectName: "screenPreviewSkeleton"

            anchors.fill: parent
            radius: Theme.radiusSm
            visible: root.src.length > 0 && over.status !== Image.Ready && under.status !== Image.Ready && over.status !== Image.Error && under.status !== Image.Error
        }

        Image {
            id: under

            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        Image {
            id: over

            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        NumberAnimation {
            id: fadeIn

            target: over
            property: "opacity"
            from: 0
            to: 1
            duration: Theme.duration(root.fadeMs)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.fadeCurve
        }

        Rectangle {
            anchors.fill: parent
            visible: root.src.length === 0
            color: Theme.previewPlaceholderBg

            Text {
                anchors.fill: parent
                anchors.margins: root.placeholderPadding
                text: root.placeholder
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.placeholderLabelSize
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
