import QtQuick

Button {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int iconSize: 20

    // ============================
    // Main logic
    // ============================
    signal refreshRequested()

    variant: "primary"
    leftPadding: 8
    rightPadding: 8
    onClicked: root.refreshRequested()

    Icon {
        name: "refresh"
        size: root.iconSize
        color: root.labelColor
    }
}
