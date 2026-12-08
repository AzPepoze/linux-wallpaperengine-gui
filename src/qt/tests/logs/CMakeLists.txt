qt_add_executable(tst_log_model tst_log_model.cpp)
target_link_libraries(tst_log_model PRIVATE wpe_core Qt6::Test)
add_test(NAME tst_log_model COMMAND tst_log_model)

qt_add_executable(tst_logs_view tst_main.cpp)
target_link_libraries(tst_logs_view PRIVATE wpe_core Qt6::QuickTest)
add_test(NAME tst_logs_view
    COMMAND tst_logs_view -input ${CMAKE_CURRENT_SOURCE_DIR} -import ${CMAKE_BINARY_DIR}/qml)
set_tests_properties(tst_logs_view PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

qt_add_executable(wpe_logs_screenshot logs_screenshot.cpp)
target_link_libraries(wpe_logs_screenshot PRIVATE wpe_core Qt6::Quick Qt6::QuickControls2)
target_compile_definitions(wpe_logs_screenshot PRIVATE
    WPE_QML_IMPORT_DIR="${CMAKE_BINARY_DIR}/qml"
    WPE_LOGS_SHOT_QML="${CMAKE_CURRENT_SOURCE_DIR}/ShotWindow.qml")
