// ============================
// Config
// ============================
var PAGE_URL = "https://steamcommunity.com/sharedfiles/filedetails/?id=";

// ============================
// Helpers
// ============================
function pageUrl(fileId) {
    return PAGE_URL + fileId;
}

function viewPageItem(label, fileId, openUrl, enabled) {
    return {
        label: label,
        icon: "open_in_new",
        disabled: !enabled,
        action: () => openUrl(pageUrl(fileId))
    };
}
