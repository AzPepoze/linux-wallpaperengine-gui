#pragma once

#include "SteamTypes.h"

#include <QList>
#include <QString>

#include <optional>

namespace lwpe_gui::steam {

class SteamAdapter
{
public:
    SteamAdapter() = default;
    SteamAdapter(const SteamAdapter&) = delete;
    SteamAdapter& operator=(const SteamAdapter&) = delete;
    virtual ~SteamAdapter() = default;

    virtual bool initialize(quint32 appId) = 0;
    virtual QString unavailableReason() const = 0;
    virtual void pumpCallbacks() = 0;

    virtual void getItems(const QList<quint64>& ids, ResultCallback<QList<SteamItem>> done) = 0;
    virtual void getItem(quint64 id, ResultCallback<std::optional<SteamItem>> done) = 0;
    virtual void getAllItems(const SteamQuery& query, ResultCallback<SteamPage> done) = 0;
    virtual void subscribe(quint64 id, ResultCallback<bool> done) = 0;
    virtual void unsubscribe(quint64 id, ResultCallback<bool> done) = 0;
    virtual bool downloadItem(quint64 id) = 0;

    virtual QList<quint64> subscribedItems() const = 0;
    virtual quint32 itemState(quint64 id) const = 0;
    virtual std::optional<SteamDownloadInfo> downloadInfo(quint64 id) const = 0;
    virtual std::optional<SteamInstallInfo> installInfo(quint64 id) const = 0;
};

} // namespace lwpe_gui::steam
