add_library(wpe_app STATIC app_services.cpp)
target_include_directories(wpe_app PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(wpe_app PUBLIC wpe_core wpe_steam wpe_workshop_model Qt6::Qml)
