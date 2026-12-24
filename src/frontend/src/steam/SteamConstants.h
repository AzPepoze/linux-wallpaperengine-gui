#pragma once

#include <QString>
#include <QtGlobal>

#include <array>

namespace lwpe_gui::steam {

inline constexpr quint32 kWallpaperEngineAppId = 431960;
inline constexpr int kFirstPage = 1;
inline constexpr int kDefaultPageSize = 50;
inline constexpr int kSteamPageSize = 50;
inline constexpr int kTagCountForcingAnyMatch = 3;
inline constexpr quint32 kDefaultQueryType = 13;
inline constexpr quint32 kDefaultItemType = 13;
inline constexpr std::array<quint32, 4> kFallbackQueryTypes {13, 1, 2, 9};
inline constexpr std::array<quint32, 2> kFallbackItemTypes {13, 0};
inline constexpr quint32 kStateDownloading = 16;
inline constexpr quint32 kStateDownloadPending = 32;
inline constexpr int kPumpIntervalMs = 100;
inline constexpr int kDownloadPollTicks = 10;
inline const QString kNotInitializedError = QStringLiteral("Steamworks client not initialized");
inline const QString kInvalidItemIdError = QStringLiteral("Invalid Steam item id");
inline const QString kLogDownloadRequested = QStringLiteral("Workshop download requested id=%1 started");
inline const QString kLogItemPollFormat = QStringLiteral("Subscribed item id=%1 state=%2 download=%3 installed=%4");
inline const QString kLogDownloadNone = QStringLiteral("none");
inline const QString kLogInstalledYes = QStringLiteral("yes");
inline const QString kLogInstalledNo = QStringLiteral("no");

} // namespace lwpe_gui::steam
