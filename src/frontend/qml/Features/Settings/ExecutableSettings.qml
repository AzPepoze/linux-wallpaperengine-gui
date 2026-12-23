import QtQuick
import QtQuick.Dialogs
import LwpeGui.Controls
import "SettingsSchema.js" as Schema

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var settings
    required property var tr
    required property var detectedPaths
    required property var desktop
    readonly property string mismatchText: "The selected file \"%1\" does not match the expected name \"" + Schema.executableName + "\". Are you sure you want to use this file?"
    readonly property string missingText: "The selected file does not exist or is not accessible."

    // ============================
    // State
    // ============================

    property string pendingBinary: ""

    // ============================
    // Helpers
    // ============================

    signal actionRequested(string action, var payload)

    function fileNameOf(path) {
        return path.split("/").pop()
    }

    function isExpectedBinary(path) {
        return root.desktop.fileExists(path) && root.fileNameOf(path) === Schema.executableName
    }

    function chooseBinary(path) {
        if (!path)
            return
        if (root.isExpectedBinary(path)) {
            root.settings.set(Schema.keys.binaryLocation, path)
            return
        }
        if (!root.desktop.fileExists(path)) {
            missingDialog.text = root.missingText
            missingDialog.open()
            return
        }
        root.pendingBinary = path
        mismatchDialog.text = root.mismatchText.replace("%1", root.fileNameOf(path))
        mismatchDialog.open()
    }

    function clearBinary() {
        root.settings.set(Schema.keys.binaryLocation, "")
        binaryBrowse.location = ""
    }

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 16

    MessageDialog {
        id: missingDialog

        objectName: "missingDialog"
        buttons: MessageDialog.Ok
        onAccepted: root.clearBinary()
        onRejected: root.clearBinary()
    }

    MessageDialog {
        id: mismatchDialog

        buttons: MessageDialog.Ok | MessageDialog.Cancel
        onAccepted: root.settings.set(Schema.keys.binaryLocation, root.pendingBinary)
        onRejected: root.clearBinary()
    }

    SettingItem {
        width: parent.width
        vertical: true
        label: root.tr("settings.executable.binaryLocation")
        description: root.tr("settings.executable.binaryLocationDesc")
        controls: [
            Browse {
                id: binaryBrowse

                width: parent.width
                location: root.settings.value(Schema.keys.binaryLocation) ?? ""
                placeholder: root.tr("settings.executable.binaryPlaceholder")
                onEdited: path => {
                    if (path === "" || root.isExpectedBinary(path))
                        root.settings.set(Schema.keys.binaryLocation, path)
                }
                onSelected: path => root.chooseBinary(path)
            }
        ]
    }

    SettingItem {
        width: parent.width
        vertical: true
        label: root.tr("settings.executable.wallpaperEngineDir")
        description: root.tr("settings.executable.wallpaperEngineDirDesc")
        controls: [
            Column {
                width: parent.width
                spacing: 24

                Browse {
                    width: parent.width
                    dir: true
                    location: root.settings.value(Schema.keys.wallpaperEngineDir) ?? ""
                    placeholder: root.tr("settings.executable.weDirPlaceholder")
                    onEdited: path => root.settings.set(Schema.keys.wallpaperEngineDir, path)
                    onSelected: path => root.settings.set(Schema.keys.wallpaperEngineDir, path)
                }

                DetectedPathCard {
                    valid: root.detectedPaths.assetsValid
                    path: root.detectedPaths.assetsPath
                    emptyText: root.tr("settings.executable.noWeDirFound")
                    tr: root.tr
                    onOpenRequested: root.actionRequested("openPath", root.detectedPaths.assetsPath)
                }
            }
        ]
    }

    SettingItem {
        width: parent.width
        vertical: true
        label: root.tr("settings.executable.workshopDir")
        description: root.tr("settings.executable.workshopDirDesc")
        controls: [
            Column {
                width: parent.width
                spacing: 24

                Browse {
                    width: parent.width
                    dir: true
                    location: root.settings.value(Schema.keys.workshopDir) ?? ""
                    placeholder: root.tr("settings.executable.workshopDirPlaceholder")
                    onEdited: path => root.settings.set(Schema.keys.workshopDir, path)
                    onSelected: path => root.settings.set(Schema.keys.workshopDir, path)
                }

                DetectedPathCard {
                    valid: root.detectedPaths.workshopValid
                    path: root.detectedPaths.wallpaperPath
                    emptyText: root.tr("settings.executable.noWorkshopDirFound")
                    tr: root.tr
                    onOpenRequested: root.actionRequested("openPath", root.detectedPaths.wallpaperPath)
                }
            }
        ]
    }

    ListSetting {
        settings: root.settings
        settingKey: Schema.keys.steamPaths
        pathMode: true
        label: root.tr("settings.executable.steamSearchPaths")
        description: root.tr("settings.executable.steamSearchPathsDesc")
        placeholder: root.tr("settings.executable.steamPathsPlaceholder")
    }

    ListSetting {
        settings: root.settings
        settingKey: Schema.keys.extraWallpaperDirs
        pathMode: true
        label: root.tr("settings.executable.extraWallpaperDirs")
        description: root.tr("settings.executable.extraWallpaperDirsDesc")
        placeholder: root.tr("settings.executable.extraWallpaperDirsPlaceholder")
    }
}
