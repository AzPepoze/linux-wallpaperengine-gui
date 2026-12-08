qt_add_qml_module(wpe_features_display
    URI Wpe.Features.Display
    VERSION 1.0
    QML_FILES
        DisplayBar.qml
        DisplayManager.qml
        ScreenPreview.qml
        WallpaperIndex.qml
)
target_link_libraries(wpe_features_display PUBLIC wpe_features_wallpaper wpe_controls wpe_theme Qt6::Quick)
