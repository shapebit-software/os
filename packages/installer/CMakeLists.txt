cmake_minimum_required(VERSION 3.25)
project(installer VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS Core DBus Quick QuickControls2 Test LinguistTools)
qt_standard_project_setup(REQUIRES 6.8)
find_package(PkgConfig REQUIRED)
pkg_check_modules(xkbcommon REQUIRED IMPORTED_TARGET xkbcommon)
pkg_check_modules(qrencode REQUIRED IMPORTED_TARGET libqrencode)
include(GNUInstallDirs)
enable_testing()

# Themes, the desktop's colors, and Wallpaper, the wallpapers, are QML modules
# of the image, which the installer medium carries in Qt's own folder. Built
# from the repository, the installer takes them from the image's source
# instead, for tooling and tests: the folders that hold them.
set(QML_MODULE_PATHS ""
    CACHE STRING "The folders that hold the Themes and Wallpaper QML modules, if not Qt's own")
# For the tests' QML_IMPORT_PATH.
string(JOIN ":" QML_MODULE_PATH ${QML_MODULE_PATHS})

# installer-backend and installerctl are Rust (Cargo.toml). The spec builds
# them with %cargo_build and names the folder they are in; otherwise cargo
# builds them here, with Fedora's crates (.cargo/config.toml).
set(RUST_PROGRAMS "" CACHE PATH "The folder of the built installer-backend and installerctl; empty builds them")
set(CARGO_TARGET ${CMAKE_BINARY_DIR}/cargo)
if(NOT RUST_PROGRAMS)
    set(RUST_PROGRAMS ${CARGO_TARGET}/debug)
    add_custom_target(programs ALL
        COMMAND cargo generate-lockfile --offline --quiet
        COMMAND cargo build --offline --quiet --target-dir ${CARGO_TARGET}
        WORKING_DIRECTORY ${PROJECT_SOURCE_DIR} USES_TERMINAL)
endif()

add_subdirectory(interface)
add_subdirectory(backend)
add_subdirectory(ui)
add_subdirectory(tests)

# Both programs' units are enabled by the preset; each program installs its own.
install(FILES units.preset
        DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/systemd/system-preset RENAME 50-installer.preset)
