#pragma once

#include <QString>

#include <functional>

namespace lwpe_gui::steam {

// The folder libsteam_api.so must see as HOME to reach the Steam client. Native Steam wins while it runs;
// otherwise Flatpak Steam's data folder is used when it has a client. Returns `home` when there is no Flatpak client.
QString findSteamHome(const QString& home, const std::function<bool(qint64)>& isSteamProcess);

// True when `pid` is a running process named "steam" (/proc/<pid>/comm).
bool isSteamProcess(qint64 pid);

} // namespace lwpe_gui::steam
