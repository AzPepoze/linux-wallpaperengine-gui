qt_add_executable(wpe-gallery main.cpp)

qt_add_qml_module(wpe-gallery
    URI Wpe.Gallery
    VERSION 1.0
    QML_FILES
        Gallery.qml
)
target_link_libraries(wpe-gallery PRIVATE wpe_controls Qt6::Quick Qt6::QuickControls2)
