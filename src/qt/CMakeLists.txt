cmake_minimum_required(VERSION 3.22)

project(linux-wallpaperengine-gui-qt VERSION 0.1.0 LANGUAGES CXX)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
add_compile_options(-Wall -Wextra -Werror)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 QuickDialogs2 Network Test QuickTest)
qt_standard_project_setup(REQUIRES 6.5)
qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)

enable_testing()

# ============================
# Config
# ============================

set(WPE_REPO_ROOT ${CMAKE_CURRENT_SOURCE_DIR}/../..)
set(WPE_LOCALES_DIR ${WPE_REPO_ROOT}/src/frontend/svelte/core/i18n/locales)
file(GLOB WPE_LOCALE_FILES CONFIGURE_DEPENDS ${WPE_LOCALES_DIR}/*/*.json)
file(READ ${WPE_REPO_ROOT}/package.json WPE_PACKAGE_JSON)
string(JSON WPE_APP_VERSION_FROM_PACKAGE GET "${WPE_PACKAGE_JSON}" version)

# ============================
# Core library
# ============================

add_library(wpe_core OBJECT
    src/core/backend_client.cpp
    src/core/color_math.cpp
    src/core/i18n.cpp
    src/core/log_categories.cpp
    src/core/logger.cpp
    src/core/markup_convert.cpp
    src/core/median_cut.cpp
    src/core/network_factory.cpp
    src/core/settings_store.cpp
    src/core/theme_engine.cpp
    src/models/log_model.cpp
    src/models/wallpaper_model.cpp
    src/platform/desktop_actions.cpp
)
target_include_directories(wpe_core PUBLIC src/core src/models src/platform)
target_link_libraries(wpe_core PUBLIC Qt6::Core Qt6::Gui Qt6::Qml Qt6::Network)
qt_add_resources(wpe_core wpe_locales
    PREFIX /i18n/locales
    BASE ${WPE_LOCALES_DIR}
    FILES ${WPE_LOCALE_FILES}
)

# ============================
# Optional parts owned by other modules
# ============================

add_subdirectory(src/models)
add_subdirectory(src/app)
if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/src/steam/CMakeLists.txt)
    add_subdirectory(src/steam)
endif()
if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/qml/CMakeLists.txt)
    add_subdirectory(qml)
endif()
add_subdirectory(tests/logs)
add_subdirectory(tests/app)

# ============================
# Application
# ============================

qt_add_executable(linux-wallpaperengine-gui-qt src/main.cpp)
target_compile_definitions(linux-wallpaperengine-gui-qt PRIVATE WPE_APP_VERSION="${WPE_APP_VERSION_FROM_PACKAGE}")
target_link_libraries(linux-wallpaperengine-gui-qt PRIVATE wpe_app wpe_app_qml wpe_steam Qt6::Quick Qt6::QuickControls2)

# ============================
# Tests
# ============================

set(WPE_TESTS
    tst_backend_client
    tst_wallpaper_model
    tst_logger
    tst_i18n
    tst_median_cut
    tst_settings_store
    tst_theme_engine
)

foreach(test_name IN LISTS WPE_TESTS)
    qt_add_executable(${test_name} tests/core/${test_name}.cpp)
    target_link_libraries(${test_name} PRIVATE wpe_core Qt6::Test)
    add_test(NAME ${test_name} COMMAND ${test_name})
endforeach()

add_subdirectory(tests/home)
add_subdirectory(tests/display)
add_subdirectory(tests/playlist)
add_subdirectory(tests/filter)
add_subdirectory(tests/sidebar)
