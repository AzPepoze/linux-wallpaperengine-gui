#include "SteamLibraryLookup.h"

#include <QDir>
#include <QFileInfo>
#include <QStringList>

namespace lwpe_gui::steam {

// ============================
// Config
// ============================

namespace {

    const char* const kLibraryName = "libsteam_api.so";
    const char* const kDevLibraryRelativePath = "build/third_party/steamworks/linux64/libsteam_api.so";
    const int kMaxParentLevels = 8;

    // ============================
    // Helpers
    // ============================

    QStringList devTreeCandidates(const QString& startDir)
    {
        QStringList candidates;
        QDir dir(startDir);
        for (int level = 0; level <= kMaxParentLevels; ++level) {
            candidates << dir.filePath(QString::fromLatin1(kDevLibraryRelativePath));
            if (!dir.cdUp()) {
                break;
            }
        }
        return candidates;
    }

    QStringList candidateLibraryPaths(const QString& appDir, const QString& cwd, const QString& envValue)
    {
        QStringList candidates;
        if (!appDir.isEmpty()) {
            candidates << QDir(appDir).filePath(QString::fromLatin1(kLibraryName));
        }

        if (!envValue.isEmpty()) {
            const bool isDirectory = QFileInfo(envValue).isDir();
            candidates << (isDirectory ? QDir(envValue).filePath(QString::fromLatin1(kLibraryName)) : envValue);
        }

        candidates << devTreeCandidates(cwd);
        if (!appDir.isEmpty()) {
            candidates << devTreeCandidates(appDir);
        }
        return candidates;
    }

} // namespace

// ============================
// Main logic
// ============================

QString findSteamLibrary(const QString& appDir, const QString& cwd, const QString& envValue)
{
    for (const QString& candidate : candidateLibraryPaths(appDir, cwd, envValue)) {
        const QFileInfo info(candidate);
        if (info.isFile()) {
            return info.absoluteFilePath();
        }
    }
    return {};
}

} // namespace lwpe_gui::steam
