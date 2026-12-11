#pragma once

#include "SteamTypes.h"

#include <QStringList>
#include <QVariant>
#include <QVariantMap>

#include <optional>

namespace lwpe_gui::steam {

QVariantMap toUiItem(const SteamItem& item);
QVariantList toUiItems(const QList<SteamItem>& items);
QVariant toUiItemOrNull(const std::optional<SteamItem>& item);
QVariantMap toUiQueryResult(const SteamPage& page);
QVariant toUiDownloadInfo(const std::optional<SteamDownloadInfo>& info);
QVariant toUiInstallInfo(const std::optional<SteamInstallInfo>& info);
std::optional<quint64> parseItemId(const QString& fileId);
std::optional<QList<quint64>> parseItemIds(const QStringList& fileIds);

} // namespace lwpe_gui::steam
