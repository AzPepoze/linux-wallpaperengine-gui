set_source_files_properties(Navigation.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(Overlays.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(Strings.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(wpe_layout
    URI Wpe.Layout
    VERSION 1.0
    QML_FILES
        Navigation.qml
        Overlays.qml
        Strings.qml
        Topbar.qml
        Toolbar.qml
        SidebarShell.qml
        SidebarEmpty.qml
        ProblemsDialog.qml
        ViewSlot.qml
    RESOURCES
        icons/steam.png
)
target_link_libraries(wpe_layout PUBLIC wpe_controls wpe_theme Qt6::Quick Qt6::QuickControls2)
