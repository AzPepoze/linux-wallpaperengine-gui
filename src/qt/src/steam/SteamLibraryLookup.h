#pragma once

#include <QString>

namespace wpe::steam {

// Pure search for libsteam_api.so. Order: appDir, envValue (file or dir), cwd and its parents,
// then appDir and its parents. An empty appDir or envValue skips that step. Returns "" when not found.
QString findSteamLibrary(const QString& appDir, const QString& cwd, const QString& envValue);

} // namespace wpe::steam
