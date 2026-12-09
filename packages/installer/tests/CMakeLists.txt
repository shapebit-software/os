# The installer's tests, run by CTest: those labelled unit with make test-unit,
# those labelled integration with make test-integration.

# The backend's and installerctl's own tests (cargo's), without D-Bus or a real disk.
add_test(NAME backend COMMAND cargo test --offline --quiet --target-dir ${CARGO_TARGET}
         WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
set_tests_properties(backend PROPERTIES LABELS unit)

# The pages, clicked through against the simulated backend on a private bus.
qt_add_executable(tst_ui tst_ui.cpp)
target_link_libraries(tst_ui PRIVATE ui uiplugin Qt6::Test)
target_compile_definitions(tst_ui PRIVATE INSTALLER_BACKEND="${RUST_PROGRAMS}/installer-backend")
add_test(NAME ui COMMAND dbus-run-session -- $<TARGET_FILE:tst_ui>)
set_tests_properties(ui PROPERTIES LABELS integration
                     ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QML_XHR_ALLOW_FILE_READ=1;QML_IMPORT_PATH=${QML_MODULE_PATH}")

# The D-Bus interface, exercised by installerctl against the simulated backend.
add_test(NAME interface COMMAND dbus-run-session -- python3 ${CMAKE_CURRENT_SOURCE_DIR}/tst_interface.py
         ${RUST_PROGRAMS}/installer-backend ${RUST_PROGRAMS}/installerctl)
set_tests_properties(interface PROPERTIES LABELS integration)
