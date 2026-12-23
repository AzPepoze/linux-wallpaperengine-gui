import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string severity: "info"
    property string icon: root.defaultIconFor(root.severity)
    property string title: ""
    property string message: ""
    property string actionText: ""
    property url image: ""
    property Component actions: null
    readonly property bool hasImage: root.image.toString() !== ""
    property bool busy: false
    readonly property int badgeSize: 64
    readonly property int iconSize: 32
    readonly property int titleGap: 16
    readonly property int messageGap: 8
    readonly property int actionGap: 20
    readonly property int maxMessageWidth: 420
    readonly property real badgeAlpha: 0.15
    readonly property int riseDistance: 8
    readonly property int titleSize: 22
    readonly property int messageSize: 16
    readonly property int actionLabelSize: 14
    readonly property color severityColor: root.colorFor(root.severity)
    readonly property real availableWidth: root.parent ? root.parent.width : root.maxMessageWidth + 2 * Theme.pageMargin
    readonly property real contentWidth: Math.max(root.badgeSize, Math.min(root.maxMessageWidth, root.availableWidth - 2 * Theme.pageMargin))

    signal actionTriggered()

    // ============================
    // Helpers
    // ============================
    function defaultIconFor(name) {
        switch (name) {
        case "warn":
            return "warning"
        case "error":
            return "error"
        default:
            return "info"
        }
    }

    function colorFor(name) {
        switch (name) {
        case "warn":
            return Theme.warnBg
        case "error":
            return Theme.errorBg
        default:
            return Theme.btnPrimaryBg
        }
    }

    function playEnter() {
        enterAnimation.restart()
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: body.width
    implicitHeight: body.implicitHeight

    onVisibleChanged: {
        if (visible)
            root.playEnter()
    }

    Component.onCompleted: {
        if (visible)
            root.playEnter()
    }

    Column {
        id: body

        objectName: "statusBody"

        anchors.centerIn: parent
        width: root.contentWidth
        opacity: 0
        transform: Translate {
            id: rise

            y: root.riseDistance
        }

        Rectangle {
            id: badge

            objectName: "statusBadge"

            anchors.horizontalCenter: parent.horizontalCenter
            width: root.badgeSize
            height: root.badgeSize
            radius: width / 2
            color: root.hasImage ? "transparent" : Qt.alpha(root.severityColor, root.badgeAlpha)

            Icon {
                id: statusIcon

                objectName: "statusIcon"

                anchors.centerIn: parent
                opacity: !root.busy && !root.hasImage ? 1 : 0
                visible: opacity > 0
                name: root.icon
                size: root.iconSize
                color: root.severityColor

                Behavior on opacity {
                    EasedAnimation { duration: Theme.durationBase }
                }
            }

            Image {
                anchors.fill: parent
                opacity: !root.busy && root.hasImage ? 1 : 0
                visible: opacity > 0
                source: root.image
                sourceSize.width: root.badgeSize * 2
                sourceSize.height: root.badgeSize * 2
                fillMode: Image.PreserveAspectFit

                Behavior on opacity {
                    EasedAnimation { duration: Theme.durationBase }
                }
            }

            Spinner {
                id: statusSpinner

                objectName: "statusSpinner"

                anchors.centerIn: parent
                shown: root.busy
            }
        }

        Item {
            width: 1
            height: titleText.visible ? root.titleGap : 0
        }

        Text {
            id: titleText

            objectName: "statusTitle"

            visible: root.title !== ""
            width: parent.width
            text: root.title
            color: Theme.textColor
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
            font.pixelSize: root.titleSize
            font.weight: Font.Bold
        }

        Item {
            width: 1
            height: titleText.visible && messageText.visible ? root.messageGap : 0
        }

        Text {
            id: messageText

            objectName: "statusMessage"

            visible: root.message !== ""
            width: parent.width
            text: root.message
            color: Theme.textMuted
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
            font.pixelSize: root.messageSize
        }

        Item {
            width: 1
            height: actionButton.visible || actionsLoader.active ? root.actionGap : 0
        }

        Loader {
            id: actionsLoader

            anchors.horizontalCenter: parent.horizontalCenter
            active: root.actions !== null
            sourceComponent: root.actions
        }

        Button {
            id: actionButton

            objectName: "statusActionButton"

            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.actionText !== "" && !actionsLoader.active
            variant: root.severity === "error" ? "danger" : "primary"
            onClicked: root.actionTriggered()

            Text {
                text: root.actionText
                color: actionButton.labelColor
                font.family: Theme.fontFamily
                font.pixelSize: root.actionLabelSize
                font.weight: Font.DemiBold
            }
        }
    }

    ParallelAnimation {
        id: enterAnimation

        EasedAnimation {
            target: body
            property: "opacity"
            from: 0
            to: 1
            duration: Theme.durationSlow
        }
        EasedAnimation {
            target: rise
            property: "y"
            from: root.riseDistance
            to: 0
            duration: Theme.durationSlow
        }
    }
}
