set(WPE_WORKSHOP_REPO_ROOT ${CMAKE_CURRENT_SOURCE_DIR}/../../../../..)
set(WPE_WORKSHOP_ICON_DIR ${WPE_WORKSHOP_REPO_ROOT}/src/frontend/svelte/ui/icons)

add_library(wpe_workshop_model STATIC ${CMAKE_CURRENT_SOURCE_DIR}/../../../src/models/workshop_model.cpp)
target_include_directories(wpe_workshop_model PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/../../../src/models)
target_link_libraries(wpe_workshop_model PUBLIC Qt6::Core)

qt_add_qml_module(wpe_workshop
    URI Wpe.Features.Workshop
    VERSION 1.0
    QML_FILES
        WorkshopView.qml
        WorkshopController.qml
        WorkshopStore.qml
        WorkshopQuery.js
        SteamCall.qml
        WorkshopControls.qml
        BrowseTab.qml
        ActionButton.qml
        BrowsePagination.qml
        SteamFallback.qml
        WorkshopCard.qml
        WorkshopRow.qml
        StatChip.qml
        DownloadedBadge.qml
        Spinner.qml
)
target_link_libraries(wpe_workshop PUBLIC wpe_workshop_model wpe_controls wpe_theme Qt6::Quick)

qt_add_resources(wpe_workshop wpe_workshop_assets
    PREFIX /workshop
    BASE ${WPE_WORKSHOP_ICON_DIR}
    FILES ${WPE_WORKSHOP_ICON_DIR}/steam.png
)

add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../tests/workshop tests)
