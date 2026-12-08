#pragma once

#include "SteamAdapter.h"

namespace wpe::steam {

// Placeholder until the Steamworks flat API declarations are vendored; always unavailable.
class SteamworksAdapter final : public SteamAdapter
{
public:
    bool initialize(quint32 appId) override;
    QString unavailableReason() const override;
    void pumpCallbacks() override;
    void getItems(const QList<quint64>& ids, ResultCallback<QList<SteamItem>> done) override;
    void getItem(quint64 id, ResultCallback<std::optional<SteamItem>> done) override;
    void getAllItems(const SteamQuery& query, ResultCallback<SteamPage> done) override;
    void subscribe(quint64 id, ResultCallback<bool> done) override;
    void unsubscribe(quint64 id, ResultCallback<bool> done) override;
    QList<quint64> subscribedItems() const override;
    quint32 itemState(quint64 id) const override;
    std::optional<SteamDownloadInfo> downloadInfo(quint64 id) const override;
    std::optional<SteamInstallInfo> installInfo(quint64 id) const override;
};

} // namespace wpe::steam
