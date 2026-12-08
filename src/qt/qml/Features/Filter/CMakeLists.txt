qt_add_qml_module(wpe_features_filter
    URI Wpe.Features.Filter
    VERSION 1.0
    QML_FILES
        FilterButton.qml
        FilterCategorySection.qml
        FilterCatalog.js
        FilterGroupSection.qml
        FilterItem.qml
        FilterPanel.qml
        FilterQuery.js
)
target_link_libraries(wpe_features_filter PUBLIC wpe_controls wpe_theme wpe_layout wpe_features_wallpaper Qt6::Quick)
