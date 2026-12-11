#pragma once

#include <QString>

namespace lwpe_gui::steam {

// Pure search for libsteam_api.so. Order: appDir, envValue (file or dir), cwd and its parents,
// then appDir and its parents. An empty appDir or envValue skips that step. Returns "" when not found.
QString findSteamLibrary(const QString& appDir, const QString& cwd, const QString& envValue);

} // namespace lwpe_gui::steam
