pragma Singleton

import QtQuick

FontLoader {
    id: iconFont

    // ============================
    // Config
    // ============================
    source: "fonts/material-icons.woff2"

    // ============================
    // State
    // ============================
    readonly property string family: iconFont.name
}
