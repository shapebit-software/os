# The UI's D-Bus proxy, generated from software.shapebit.Installer.xml.
set_source_files_properties(software.shapebit.Installer.xml PROPERTIES INCLUDE names.h)
qt_add_dbus_interface(client_sources software.shapebit.Installer.xml installerinterface)

add_library(client STATIC ${client_sources} names.h)
target_include_directories(client PUBLIC ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_CURRENT_BINARY_DIR})
target_link_libraries(client PUBLIC Qt6::Core Qt6::DBus)
