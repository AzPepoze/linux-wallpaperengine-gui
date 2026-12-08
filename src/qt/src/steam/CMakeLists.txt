cmake_minimum_required(VERSION 3.21)
project(wpe_steam VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core)

set(WPE_STEAM_SOURCES
    AdapterSteamService.cpp
    FakeAdapter.cpp
    FakeSteamService.cpp
    SteamItemMapper.cpp
    SteamLogging.cpp
    SteamQueryOptions.cpp
    SteamQueryRunner.cpp
    SteamService.cpp
    SteamworksAdapter.cpp
    SteamworksService.cpp
)

set(WPE_STEAM_HEADERS
    AdapterSteamService.h
    FakeAdapter.h
    FakeSteamService.h
    SteamAdapter.h
    SteamConstants.h
    SteamItemMapper.h
    SteamLogging.h
    SteamQueryOptions.h
    SteamQueryRunner.h
    SteamService.h
    SteamTypes.h
    SteamworksAdapter.h
    SteamworksService.h
)

add_library(wpe_steam STATIC ${WPE_STEAM_SOURCES} ${WPE_STEAM_HEADERS})
set_target_properties(wpe_steam PROPERTIES AUTOMOC ON)
target_include_directories(wpe_steam PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(wpe_steam PUBLIC Qt6::Core)
target_compile_options(wpe_steam PRIVATE -Wall -Wextra -Wpedantic)

qt_add_resources(wpe_steam steam_resources PREFIX "/steam" FILES resources/canned_items.json)

option(WPE_STEAM_BUILD_TESTS "Build the steam module tests" ON)
if(WPE_STEAM_BUILD_TESTS)
    enable_testing()
    add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../tests/steam tests)
endif()
