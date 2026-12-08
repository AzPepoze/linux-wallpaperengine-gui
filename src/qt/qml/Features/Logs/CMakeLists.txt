qt_add_qml_module(wpe_features_logs
    URI Wpe.Features.Logs
    VERSION 1.0
    QML_FILES
        LogsView.qml
        LogLine.qml
        LogIconButton.qml
        LogSourceTab.qml
        LogToolbar.qml
        LogText.js
)
target_link_libraries(wpe_features_logs PUBLIC wpe_controls wpe_theme Qt6::Quick Qt6::QuickControls2 Qt6::QuickDialogs2)
