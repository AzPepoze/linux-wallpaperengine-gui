qt_add_qml_module(wpe_features_home
    URI Wpe.Features.Home
    VERSION 1.0
    QML_FILES
        HomeView.qml
        StatusSearch.qml
        WallpaperContainer.qml
        WallpaperItemGrid.qml
        WallpaperItemList.qml
        WallpaperToolbar.qml
)
target_link_libraries(wpe_features_home PUBLIC wpe_features_wallpaper)
