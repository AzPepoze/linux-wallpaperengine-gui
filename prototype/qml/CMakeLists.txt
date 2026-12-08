cmake_minimum_required(VERSION 3.26)

project(wallpaper-proto VERSION 0.1.0 LANGUAGES CXX)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_AUTOMOC ON)
set(CMAKE_CXX_FLAGS_RELEASE "-O2 -DNDEBUG")
set(CMAKE_EXE_LINKER_FLAGS_RELEASE "${CMAKE_EXE_LINKER_FLAGS_RELEASE} -s")

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Network Quick Test)

add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../src/qt/qml ${CMAKE_BINARY_DIR}/wpe-qml)

enable_testing()

set(WPE_QT_SRC ${CMAKE_CURRENT_SOURCE_DIR}/../../src/qt/src)
set(WPE_QT_TESTS ${CMAKE_CURRENT_SOURCE_DIR}/../../src/qt/tests/core)

add_library(wallpaper_core STATIC
    ${WPE_QT_SRC}/core/backend_client.cpp
    ${WPE_QT_SRC}/core/log_categories.cpp
    ${WPE_QT_SRC}/models/wallpaper_model.cpp
)
target_include_directories(wallpaper_core PUBLIC ${WPE_QT_SRC}/core ${WPE_QT_SRC}/models)
target_link_libraries(wallpaper_core PUBLIC Qt6::Core Qt6::Network)

qt_add_executable(wallpaper-proto src/main.cpp)
target_link_libraries(wallpaper-proto PRIVATE wallpaper_core Qt6::Quick wpe_controls)
qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)
qt_add_qml_module(wallpaper-proto
    URI WallpaperProto
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/WallpaperCard.qml
)

qt_add_executable(tst_backend_client ${WPE_QT_TESTS}/tst_backend_client.cpp)
target_link_libraries(tst_backend_client PRIVATE wallpaper_core Qt6::Test)
add_test(NAME tst_backend_client COMMAND tst_backend_client)

qt_add_executable(tst_wallpaper_model ${WPE_QT_TESTS}/tst_wallpaper_model.cpp)
target_link_libraries(tst_wallpaper_model PRIVATE wallpaper_core Qt6::Test)
add_test(NAME tst_wallpaper_model COMMAND tst_wallpaper_model)
