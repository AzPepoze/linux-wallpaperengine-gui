qt_add_executable(tst_workshop_model tst_workshop_model.cpp)
target_link_libraries(tst_workshop_model PRIVATE wpe_workshop_model Qt6::Test)
add_test(NAME tst_workshop_model COMMAND tst_workshop_model)

qt_add_executable(wpe-workshop-tests tst_main.cpp)
target_link_libraries(wpe-workshop-tests PRIVATE wpe_workshop wpe_workshop_model Qt6::QuickTest)
add_test(NAME tst_workshop_qml
    COMMAND wpe-workshop-tests -input ${CMAKE_CURRENT_SOURCE_DIR} -import ${WPE_QML_IMPORT_DIR})
set_tests_properties(tst_workshop_qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

qt_add_executable(wpe-workshop-shot shot_main.cpp)
target_link_libraries(wpe-workshop-shot PRIVATE wpe_workshop wpe_workshop_model wpe_steam wpe_core Qt6::Quick Qt6::Test)
target_compile_definitions(wpe-workshop-shot PRIVATE
    WPE_SHOT_QML_FILE="${CMAKE_CURRENT_SOURCE_DIR}/Shot.qml")
add_test(NAME tst_workshop_shot
    COMMAND wpe-workshop-shot ${CMAKE_BINARY_DIR}/workshop.png 1200 800)
set_tests_properties(tst_workshop_shot PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
