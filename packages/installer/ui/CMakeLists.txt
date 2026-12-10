# The QML module is a library, so that the UI test can link the same pages.
qt_add_library(ui STATIC)
set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(ui
    URI Installer
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/Installer
    IMPORT_PATH ${QML_MODULE_PATHS}
    SOURCES backend.cpp backend.h display.h keyboard.cpp keyboard.h qrcode.cpp qrcode.h timezones.cpp timezones.h
    QML_FILES
        qml/Main.qml
        # Shared parts.
        qml/Theme.qml
        qml/Step.qml
        qml/Panel.qml
        qml/Mono.qml
        qml/Btn.qml
        qml/LinkButton.qml
        qml/Field.qml
        qml/Check.qml
        qml/Bar.qml
        qml/ListRow.qml
        qml/Logo.qml
        # Pages, in the order they are shown.
        qml/WelcomePage.qml
        qml/KeyboardPage.qml
        qml/NetworkPage.qml
        qml/TimeZonePage.qml
        qml/AccountPage.qml
        qml/DiskPage.qml
        qml/ProgressPage.qml
        qml/RecoveryKeyPage.qml
        qml/DonePage.qml
        qml/ErrorPage.qml
    RESOURCES
        images/horizontal.png
        images/wordmark.png)
target_include_directories(ui PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
# Its catalogs (translations/LANGUAGE.po), compiled into the program at
# :/i18n/LANGUAGE.qm: Backend.setLanguage loads one.
file(GLOB catalogs CONFIGURE_DEPENDS ${PROJECT_SOURCE_DIR}/po/*.po)
qt_add_lrelease(TS_FILES ${catalogs} OPTIONS -silent QM_FILES_OUTPUT_VARIABLE compiled)
qt_add_resources(ui translations PREFIX /i18n BASE ${CMAKE_CURRENT_BINARY_DIR} FILES ${compiled})
# libxkbcommon translates key codes for the chosen keyboard layout (see keyboard.h).
# libqrencode draws the recovery key's QR code (see qrcode.h).
target_link_libraries(ui PUBLIC client Qt6::Quick Qt6::QuickControls2 PkgConfig::xkbcommon PkgConfig::qrencode)

qt_add_executable(installer main.cpp)
target_link_libraries(installer PRIVATE ui uiplugin)
install(PROGRAMS $<TARGET_FILE:installer> TYPE BIN RENAME shapebit-installer)
install(FILES ${PROJECT_SOURCE_DIR}/ui/installer.service DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/systemd/system RENAME shapebit-installer.service)
# The unprivileged user that runs the UI.
install(FILES ${PROJECT_SOURCE_DIR}/ui/installer.sysusers DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/sysusers.d RENAME shapebit-installer.conf)
