set(WPE_DISPLAY_TEST_INCLUDES ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_CURRENT_SOURCE_DIR}/../home)

qt_add_executable(wpe-display-qml-tests tst_display_main.cpp qml_fixture.h request_probe.h)
target_include_directories(wpe-display-qml-tests PRIVATE ${WPE_DISPLAY_TEST_INCLUDES})
target_link_libraries(wpe-display-qml-tests PRIVATE wpe_core wpe_features_display Qt6::Quick Qt6::QuickTest Qt6::Test)
add_test(NAME tst_wpe_display_qml
    COMMAND wpe-display-qml-tests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml -import ${CMAKE_BINARY_DIR}/qml)
set_tests_properties(tst_wpe_display_qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

qt_add_executable(display_screenshot display_screenshot.cpp qml_fixture.h request_probe.h)
target_include_directories(display_screenshot PRIVATE ${WPE_DISPLAY_TEST_INCLUDES})
target_link_libraries(display_screenshot PRIVATE wpe_core wpe_features_display Qt6::Quick Qt6::Test)
