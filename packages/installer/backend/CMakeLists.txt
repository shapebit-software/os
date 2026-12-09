install(PROGRAMS ${RUST_PROGRAMS}/installer-backend DESTINATION ${CMAKE_INSTALL_LIBEXECDIR})
install(PROGRAMS ${RUST_PROGRAMS}/installerctl TYPE BIN)
install(FILES installer-backend.service DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/systemd/system)
# Who may call the backend on the system bus: only the UI's user.
install(FILES dbus-policy.conf DESTINATION ${CMAKE_INSTALL_DATADIR}/dbus-1/system.d RENAME installer.conf)
