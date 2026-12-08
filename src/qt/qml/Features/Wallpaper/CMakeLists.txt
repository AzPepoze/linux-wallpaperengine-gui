qt_add_qml_module(wpe_features_wallpaper
    URI Wpe.Features.Wallpaper
    VERSION 1.0
    QML_FILES
        DownloadedBadge.qml
        Format.js
        PathWarning.qml
        StatItem.qml
        Strings.js
        WallpaperCard.qml
        WallpaperCardList.qml
)
target_link_libraries(wpe_features_wallpaper PUBLIC wpe_controls wpe_theme Qt6::Quick)
