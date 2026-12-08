qt_add_qml_module(wpe_features_sidebar
    URI Wpe.Features.Sidebar
    VERSION 1.0
    QML_FILES
        ApplyButton.qml
        LocalWallpaperContent.qml
        SidebarContent.qml
        SidebarIcon.qml
        SidebarInfoRow.qml
        SidebarMarkdown.qml
        SidebarPill.qml
        SidebarSection.qml
        WallpaperPropertyRow.qml
        WallpaperProperties.qml
        WorkshopActions.qml
        WorkshopButton.qml
        WorkshopItemContent.qml
        SidebarFormat.js
)
target_link_libraries(wpe_features_sidebar PUBLIC wpe_controls wpe_features_wallpaper wpe_theme Qt6::Quick)
