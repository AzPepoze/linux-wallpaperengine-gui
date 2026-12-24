#include "SteamHomeLookup.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>

namespace lwpe_gui::steam {

// ============================
// Config
// ============================

namespace {

    const char* const kNativeClientRelativePath = ".steam/sdk64/steamclient.so";
    const char* const kNativePidRelativePath = ".steam/steam.pid";
    const char* const kFlatpakHomeRelativePath = ".var/app/com.valvesoftware.Steam";
    const char* const kSteamProcessName = "steam";

    // ============================
    // Helpers
    // ============================

    QString pathIn(const QString& dir, const char* relativePath)
    {
        return QDir(dir).filePath(QString::fromLatin1(relativePath));
    }

    QString readText(const QString& path)
    {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly)) {
            return {};
        }
        return QString::fromUtf8(file.readAll()).trimmed();
    }

    bool clientExistsIn(const QString& home)
    {
        return QFileInfo(pathIn(home, kNativeClientRelativePath)).isFile();
    }

    bool nativeSteamRunning(const QString& home, const std::function<bool(qint64)>& isSteamProcess)
    {
        if (!clientExistsIn(home)) {
            return false;
        }
        bool isNumber = false;
        const qint64 pid = readText(pathIn(home, kNativePidRelativePath)).toLongLong(&isNumber);
        return isNumber && isSteamProcess(pid);
    }

} // namespace

// ============================
// Main logic
// ============================

QString findSteamHome(const QString& home, const std::function<bool(qint64)>& isSteamProcess)
{
    if (home.isEmpty()) {
        return {};
    }
    if (nativeSteamRunning(home, isSteamProcess)) {
        return home;
    }
    const QString flatpakHome = pathIn(home, kFlatpakHomeRelativePath);
    if (clientExistsIn(flatpakHome)) {
        return flatpakHome;
    }
    return home;
}

bool isSteamProcess(qint64 pid)
{
    const QString comm = readText(QStringLiteral("/proc/%1/comm").arg(pid));
    return comm == QString::fromLatin1(kSteamProcessName);
}

} // namespace lwpe_gui::steam
