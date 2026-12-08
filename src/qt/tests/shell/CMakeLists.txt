qt_add_executable(wpe-shell-tests tst_main.cpp)
target_link_libraries(wpe-shell-tests PRIVATE wpe_core wpe_layout Qt6::QuickTest Qt6::Core)

add_test(NAME tst_wpe_shell
    COMMAND wpe-shell-tests -input ${CMAKE_CURRENT_SOURCE_DIR} -import ${WPE_QML_IMPORT_DIR})
set_tests_properties(tst_wpe_shell PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
