set(WPE_PLAYLIST_TEST_INCLUDES ${CMAKE_CURRENT_SOURCE_DIR}/../display ${CMAKE_CURRENT_SOURCE_DIR}/../home)
set(WPE_PLAYLIST_TEST_SHARED
    ${CMAKE_CURRENT_SOURCE_DIR}/../display/qml_fixture.h
    ${CMAKE_CURRENT_SOURCE_DIR}/../display/request_probe.h
)

qt_add_executable(wpe-playlist-qml-tests tst_playlist_main.cpp ${WPE_PLAYLIST_TEST_SHARED})
target_include_directories(wpe-playlist-qml-tests PRIVATE ${WPE_PLAYLIST_TEST_INCLUDES})
target_link_libraries(wpe-playlist-qml-tests PRIVATE wpe_core wpe_features_playlist Qt6::Quick Qt6::QuickTest Qt6::Test)
add_test(NAME tst_wpe_playlist_qml
    COMMAND wpe-playlist-qml-tests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml -import ${CMAKE_BINARY_DIR}/qml)
set_tests_properties(tst_wpe_playlist_qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

qt_add_executable(playlist_screenshot playlist_screenshot.cpp ${WPE_PLAYLIST_TEST_SHARED})
target_include_directories(playlist_screenshot PRIVATE ${WPE_PLAYLIST_TEST_INCLUDES})
target_link_libraries(playlist_screenshot PRIVATE wpe_core wpe_features_playlist Qt6::Quick Qt6::Test)
