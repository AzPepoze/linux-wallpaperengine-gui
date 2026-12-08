qt_add_executable(wpe-filter-qml-tests tst_filter_main.cpp)
target_include_directories(wpe-filter-qml-tests PRIVATE ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_CURRENT_SOURCE_DIR}/../home)
target_link_libraries(wpe-filter-qml-tests PRIVATE wpe_core wpe_features_filter Qt6::Quick Qt6::QuickTest Qt6::Test)
add_test(NAME tst_wpe_filter_qml
    COMMAND wpe-filter-qml-tests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml -import ${CMAKE_BINARY_DIR}/qml)
set_tests_properties(tst_wpe_filter_qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

qt_add_executable(filter_screenshot filter_screenshot.cpp)
target_include_directories(filter_screenshot PRIVATE ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_CURRENT_SOURCE_DIR}/../home)
target_link_libraries(filter_screenshot PRIVATE wpe_core wpe_features_filter Qt6::Quick Qt6::Test)
