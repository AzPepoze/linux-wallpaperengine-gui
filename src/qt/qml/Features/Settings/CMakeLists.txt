find_package(Qt6 6.5 REQUIRED COMPONENTS QuickLayouts)

qt_add_qml_module(wpe_features_settings
    URI Wpe.Features.Settings
    VERSION 1.0
    QML_FILES
        SettingsSchema.js
        SettingsState.qml
        SlideReveal.qml
        SettingsDivider.qml
        SettingsSection.qml
        SettingsNavItem.qml
        SettingsNavGroup.qml
        ToggleSetting.qml
        RangeSetting.qml
        SelectSetting.qml
        InputSetting.qml
        ListSetting.qml
        ConfirmRestart.qml
        DetectedPathCard.qml
        HookVariableTable.qml
        Settings.qml
        SettingsView.qml
        GeneralSettings.qml
        WallpaperEngineSettings.qml
        AudioSettings.qml
        InteractionSettings.qml
        ExecutableSettings.qml
        AdvancedSettings.qml
        AboutSettings.qml
    RESOURCES
        assets/app-icon.png
        assets/github.svg
)
target_link_libraries(wpe_features_settings PUBLIC wpe_controls Qt6::QuickLayouts)

add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../tests/settings tests)
