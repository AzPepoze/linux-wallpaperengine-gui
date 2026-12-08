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
