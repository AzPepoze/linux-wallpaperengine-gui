set_source_files_properties(IconFont.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(ToastManager.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(wpe_controls
    URI Wpe.Controls
    VERSION 1.0
    QML_FILES
        IconFont.qml
        ToastManager.qml
        Icon.qml
        IconButton.qml
        PathUtils.js
        ColorUtils.js
        Button.qml
        Toggle.qml
        ToggleButton.qml
        Select.qml
        Input.qml
        Range.qml
        SettingItem.qml
        SlidingCapsule.qml
        ViewToggle.qml
        SidebarToggle.qml
        ResizeHandle.qml
        EmptyState.qml
        Refresh.qml
        Collapse.qml
        ContextMenu.qml
        Toast.qml
        ApplyNotice.qml
        ListEditor.qml
        PathListEditor.qml
        ColorPicker.qml
        CopyableCode.qml
        Browse.qml
        VirtualGrid.qml
        VirtualList.qml
        SmoothWheelScroll.qml
        AppScrollBar.qml
        EdgeFadeMask.qml
    RESOURCES
        fonts/material-icons.woff2
)
target_link_libraries(wpe_controls PUBLIC wpe_theme Qt6::Quick Qt6::QuickControls2 Qt6::QuickDialogs2)
