qt_add_executable(wpe-qml-tests tst_main.cpp)
target_link_libraries(wpe-qml-tests PRIVATE Qt6::QuickTest)

add_test(NAME tst_wpe_qml
    COMMAND wpe-qml-tests -input ${CMAKE_CURRENT_SOURCE_DIR} -import ${WPE_QML_IMPORT_DIR})
set_tests_properties(tst_wpe_qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
