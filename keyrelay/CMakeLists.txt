cmake_minimum_required(VERSION 3.21)
project(panacea_keys LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick)
find_package(PkgConfig REQUIRED)
pkg_check_modules(XKB REQUIRED IMPORTED_TARGET xkbcommon)
qt_policy(SET QTP0001 NEW)
qt_add_qml_module(panaceakeys
    URI PanaceaKeys
    VERSION 1.0
    PLUGIN_TARGET panaceakeys
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/PanaceaKeys
    SOURCES keyrelay.h keyrelay.cpp
)
target_link_libraries(panaceakeys PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick PkgConfig::XKB)
