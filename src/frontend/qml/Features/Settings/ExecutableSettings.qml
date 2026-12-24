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
    readonly property string missingText: root.tr("settings.executable.binaryMissing")
    readonly property string typedBinary: root.settings.value(Schema.keys.binaryLocation) ?? ""
    readonly property string typedWallpaperEngineDir: root.settings.value(Schema.keys.wallpaperEngineDir) ?? ""
    readonly property string typedWorkshopDir: root.settings.value(Schema.keys.workshopDir) ?? ""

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
        mismatchDialog.text = root.tr("settings.executable.binaryMismatch", { file: root.fileNameOf(path), expected: Schema.executableName })
        mismatchDialog.open()
    }

    function clearBinary() {
        root.settings.set(Schema.keys.binaryLocation, "")
        binaryBrowse.location = ""
    }

    function openTarget(valid, detectedPath, typedPath) {
        return valid ? detectedPath : typedPath
    }

    function emptyCardText(typedPath, emptyKey, invalidKey) {
        return typedPath === "" ? root.tr(emptyKey) : root.tr(invalidKey)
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
            Column {
                width: parent.width
                spacing: 24

                Browse {
                    id: binaryBrowse

                    width: parent.width
                    location: root.typedBinary
                    placeholder: root.tr("settings.executable.binaryPlaceholder")
                    onEdited: path => {
                        if (path === "" || root.isExpectedBinary(path))
                            root.settings.set(Schema.keys.binaryLocation, path)
                    }
                    onSelected: path => root.chooseBinary(path)
                }

                DetectedPathCard {
                    valid: root.detectedPaths.engineValid
                    path: root.detectedPaths.enginePath
                    emptyText: root.emptyCardText(root.typedBinary, "settings.executable.noBinaryFound", "settings.executable.binaryMissing")
                    canOpen: root.detectedPaths.engineValid || root.typedBinary !== ""
                    tr: root.tr
                    onOpenRequested: root.desktop.openNearestFolder(root.openTarget(root.detectedPaths.engineValid, root.detectedPaths.enginePath, root.typedBinary))
                }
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
                    location: root.typedWallpaperEngineDir
                    placeholder: root.tr("settings.executable.weDirPlaceholder")
                    onEdited: path => root.settings.setTyped(Schema.keys.wallpaperEngineDir, path)
                    onSelected: path => root.settings.set(Schema.keys.wallpaperEngineDir, path)
                }

                DetectedPathCard {
                    valid: root.detectedPaths.assetsValid
                    path: root.detectedPaths.assetsPath
                    emptyText: root.emptyCardText(root.typedWallpaperEngineDir, "settings.executable.noWeDirFound", "settings.executable.weDirInvalid")
                    canOpen: root.detectedPaths.assetsValid || root.typedWallpaperEngineDir !== ""
                    tr: root.tr
                    onOpenRequested: root.desktop.openNearestFolder(root.openTarget(root.detectedPaths.assetsValid, root.detectedPaths.assetsPath, root.typedWallpaperEngineDir))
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
                    location: root.typedWorkshopDir
                    placeholder: root.tr("settings.executable.workshopDirPlaceholder")
                    onEdited: path => root.settings.setTyped(Schema.keys.workshopDir, path)
                    onSelected: path => root.settings.set(Schema.keys.workshopDir, path)
                }

                DetectedPathCard {
                    valid: root.detectedPaths.workshopValid
                    path: root.detectedPaths.wallpaperPath
                    emptyText: root.emptyCardText(root.typedWorkshopDir, "settings.executable.noWorkshopDirFound", "settings.executable.workshopDirInvalid")
                    canOpen: root.detectedPaths.workshopValid || root.typedWorkshopDir !== ""
                    tr: root.tr
                    onOpenRequested: root.desktop.openNearestFolder(root.openTarget(root.detectedPaths.workshopValid, root.detectedPaths.wallpaperPath, root.typedWorkshopDir))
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
        onOpenRequested: path => root.desktop.openNearestFolder(path)
    }

    ListSetting {
        settings: root.settings
        settingKey: Schema.keys.extraWallpaperDirs
        pathMode: true
        label: root.tr("settings.executable.extraWallpaperDirs")
        description: root.tr("settings.executable.extraWallpaperDirsDesc")
        placeholder: root.tr("settings.executable.extraWallpaperDirsPlaceholder")
        onOpenRequested: path => root.desktop.openNearestFolder(path)
    }
}
