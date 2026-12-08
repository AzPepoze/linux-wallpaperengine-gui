set(WPE_SIDEBAR_TESTS
    tst_markup
    tst_sidebar_theme
    tst_sidebar_properties
)

foreach(test_name IN LISTS WPE_SIDEBAR_TESTS)
    qt_add_executable(${test_name} ${test_name}.cpp)
    target_include_directories(${test_name} PRIVATE ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_CURRENT_SOURCE_DIR}/../home)
    target_link_libraries(${test_name} PRIVATE wpe_core Qt6::Test)
    add_test(NAME ${test_name} COMMAND ${test_name})
    set_tests_properties(${test_name} PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endforeach()

qt_add_executable(wpe-sidebar-qml-tests tst_sidebar_main.cpp)
target_include_directories(wpe-sidebar-qml-tests PRIVATE ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_CURRENT_SOURCE_DIR}/../home)
target_link_libraries(wpe-sidebar-qml-tests PRIVATE wpe_core wpe_features_sidebar Qt6::Quick Qt6::QuickTest Qt6::Test)
add_test(NAME tst_wpe_sidebar_qml
    COMMAND wpe-sidebar-qml-tests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml -import ${CMAKE_BINARY_DIR}/qml)
set_tests_properties(tst_wpe_sidebar_qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

qt_add_executable(sidebar_screenshot sidebar_screenshot.cpp)
target_include_directories(sidebar_screenshot PRIVATE ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_CURRENT_SOURCE_DIR}/../home)
target_link_libraries(sidebar_screenshot PRIVATE wpe_core wpe_features_sidebar Qt6::Quick Qt6::Test)
