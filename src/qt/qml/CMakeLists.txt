cmake_minimum_required(VERSION 3.26)

project(wpe-qml VERSION 0.1.0 LANGUAGES CXX)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Quick QuickControls2 QuickDialogs2 QuickTest)

qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)
set(CMAKE_AUTOMOC ON)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(QT_QML_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml)
set(WPE_QML_IMPORT_DIR ${QT_QML_OUTPUT_DIRECTORY})

enable_testing()

add_subdirectory(Theme)
add_subdirectory(Controls)
add_subdirectory(Layout)
add_subdirectory(Features/Settings)
add_subdirectory(Features/Workshop)
add_subdirectory(Gallery)
add_subdirectory(Features/Logs)
add_subdirectory(../tests/qml tests)
add_subdirectory(../tests/shell shell)
