#include "SteamworksAdapter.h"

namespace wpe::steam {

namespace {

    const QString kUnavailableReason = QStringLiteral("Steamworks SDK headers not vendored yet");

} // namespace

bool SteamworksAdapter::initialize(quint32) { return false; }

QString SteamworksAdapter::unavailableReason() const { return kUnavailableReason; }

void SteamworksAdapter::pumpCallbacks() { }

void SteamworksAdapter::getItems(const QList<quint64>&, ResultCallback<QList<SteamItem>> done)
{
    done(failedResult<QList<SteamItem>>(kUnavailableReason));
}

void SteamworksAdapter::getItem(quint64, ResultCallback<std::optional<SteamItem>> done)
{
    done(failedResult<std::optional<SteamItem>>(kUnavailableReason));
}

void SteamworksAdapter::getAllItems(const SteamQuery&, ResultCallback<SteamPage> done)
{
    done(failedResult<SteamPage>(kUnavailableReason));
}

void SteamworksAdapter::subscribe(quint64, ResultCallback<bool> done)
{
    done(failedResult<bool>(kUnavailableReason));
}

void SteamworksAdapter::unsubscribe(quint64, ResultCallback<bool> done)
{
    done(failedResult<bool>(kUnavailableReason));
}

QList<quint64> SteamworksAdapter::subscribedItems() const { return { }; }

quint32 SteamworksAdapter::itemState(quint64) const { return 0; }

std::optional<SteamDownloadInfo> SteamworksAdapter::downloadInfo(quint64) const { return std::nullopt; }

std::optional<SteamInstallInfo> SteamworksAdapter::installInfo(quint64) const { return std::nullopt; }

} // namespace wpe::steam
