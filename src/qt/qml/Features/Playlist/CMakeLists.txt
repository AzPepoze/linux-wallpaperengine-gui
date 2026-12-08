qt_add_qml_module(wpe_features_playlist
    URI Wpe.Features.Playlist
    VERSION 1.0
    QML_FILES
        PlaylistManager.qml
        PlaylistSettingsPanel.qml
        PlaylistWallpaperCard.qml
        PlaylistWallpapersPanel.qml
)
target_link_libraries(wpe_features_playlist PUBLIC wpe_features_wallpaper wpe_features_display wpe_controls wpe_theme Qt6::Quick)
