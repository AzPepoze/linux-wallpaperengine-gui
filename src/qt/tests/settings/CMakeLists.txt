qt_add_executable(wpe-settings-tests tst_main.cpp)
target_link_libraries(wpe-settings-tests PRIVATE Qt6::QuickTest)

add_test(NAME tst_wpe_settings
    COMMAND wpe-settings-tests -input ${CMAKE_CURRENT_SOURCE_DIR} -import ${WPE_QML_IMPORT_DIR})
set_tests_properties(tst_wpe_settings PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

qt_add_executable(wpe-settings-preview preview/main.cpp)
target_link_libraries(wpe-settings-preview PRIVATE wpe_core Qt6::Quick Qt6::QuickControls2)
target_compile_definitions(wpe-settings-preview PRIVATE
    WPE_SETTINGS_PREVIEW_QML="${CMAKE_CURRENT_SOURCE_DIR}/preview/Preview.qml"
    WPE_QML_IMPORT_DIR="${WPE_QML_IMPORT_DIR}")
