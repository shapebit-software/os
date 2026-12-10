# The QML module ShapeBit.Translations: a plugin, its qmldir, and its type description,
# built into BUILD/ShapeBit/Translations; BUILD is the folder to import from.
cmake_minimum_required(VERSION 3.21)
project(translations LANGUAGES CXX)

find_package(Qt6 6.5 REQUIRED COMPONENTS Qml Quick)
qt_standard_project_setup(REQUIRES 6.5)

qt_add_qml_module(translations
    URI ShapeBit.Translations
    VERSION 1.0
    PLUGIN_TARGET translations
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/ShapeBit/Translations
    SOURCES translations.hpp translations.cpp
)
set_target_properties(translations PROPERTIES LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/ShapeBit/Translations)
target_compile_options(translations PRIVATE -Wall -Wextra)
target_link_libraries(translations PRIVATE Qt6::Quick)
