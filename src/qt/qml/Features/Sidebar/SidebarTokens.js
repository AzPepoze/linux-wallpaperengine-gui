.pragma library

// Static values of the Svelte sidebar shell, matching SidebarThemeProvider::tokensFor when dynamic theme is off.
// The C++ provider is not registered as a QML singleton, so views fall back to these tokens.
function staticTokens() {
    return {
        dynamic: false,
        background: "#1e1e1e",
        bgDropdown: "#1e1e1e",
        text: Qt.rgba(1, 1, 1, 0.87),
        textMuted: Qt.rgba(1, 1, 1, 0.4),
        btnPrimaryBg: "#007bff",
        btnPrimaryHoverBg: "#53a6ff",
        btnText: Qt.rgba(1, 1, 1, 0.87),
        borderColor: Qt.rgba(1, 1, 1, 0.15),
        borderColorHover: Qt.rgba(1, 1, 1, 0.3),
        bgSurface: Qt.rgba(61 / 255, 61 / 255, 61 / 255, 0.4),
        bgSurfaceHover: Qt.rgba(1, 1, 1, 0.15),
        bgSurfaceActive: Qt.rgba(1, 1, 1, 0.08),
        btnSecondaryBg: "#2a2a2a",
        danger: "#ef4444",
        palette: []
    };
}
