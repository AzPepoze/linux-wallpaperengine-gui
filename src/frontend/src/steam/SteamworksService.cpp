#include "SteamworksService.h"

#include "SteamworksAdapter.h"

namespace wpe::steam {

SteamworksService::SteamworksService(QObject* parent)
    : AdapterSteamService(std::make_unique<SteamworksAdapter>(), parent)
{
}

} // namespace wpe::steam
