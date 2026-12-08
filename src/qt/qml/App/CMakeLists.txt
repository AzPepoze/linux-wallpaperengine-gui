qt_add_qml_module(wpe_app_qml
    URI Wpe.App
    VERSION 1.0
    QML_FILES
        Main.qml
        ThemeSync.qml
)
target_link_libraries(wpe_app_qml PUBLIC
    wpe_app
    wpe_controls
    wpe_layout
    wpe_theme
    wpe_features_home
    wpe_features_logs
    wpe_features_settings
    wpe_features_wallpaper
    wpe_workshop
    Qt6::Quick
    Qt6::QuickControls2
)
