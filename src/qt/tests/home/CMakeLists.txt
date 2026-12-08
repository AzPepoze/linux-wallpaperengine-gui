set(WPE_HOME_TESTS
    tst_filter_model
    tst_playlist_model
    tst_screen_model
)

foreach(test_name IN LISTS WPE_HOME_TESTS)
    qt_add_executable(${test_name} ${test_name}.cpp)
    target_include_directories(${test_name} PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
    target_link_libraries(${test_name} PRIVATE wpe_core Qt6::Test)
    add_test(NAME ${test_name} COMMAND ${test_name})
    set_tests_properties(${test_name} PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endforeach()

qt_add_executable(wpe-home-qml-tests tst_home_main.cpp)
target_include_directories(wpe-home-qml-tests PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(wpe-home-qml-tests PRIVATE wpe_core wpe_features_home Qt6::Quick Qt6::QuickTest Qt6::Test)
add_test(NAME tst_wpe_home_qml
    COMMAND wpe-home-qml-tests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml -import ${CMAKE_BINARY_DIR}/qml)
set_tests_properties(tst_wpe_home_qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

qt_add_executable(home_screenshot home_screenshot.cpp)
target_include_directories(home_screenshot PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(home_screenshot PRIVATE wpe_core wpe_features_home Qt6::Quick Qt6::Test)
