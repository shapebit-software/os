install(PROGRAMS ${RUST_PROGRAMS}/installer-backend DESTINATION ${CMAKE_INSTALL_LIBEXECDIR}/shapebit)
install(PROGRAMS ${RUST_PROGRAMS}/installerctl TYPE BIN RENAME shapebit-installerctl)
install(FILES installer-backend.service DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/systemd/system RENAME shapebit-installer-backend.service)
# Who may call the backend on the system bus: only the UI's user.
install(FILES software.shapebit.Installer.conf DESTINATION ${CMAKE_INSTALL_DATADIR}/dbus-1/system.d)
