#include "SteamworksService.h"

#include "SteamworksAdapter.h"

namespace lwpe_gui::steam {

SteamworksService::SteamworksService(QObject* parent)
    : AdapterSteamService(std::make_unique<SteamworksAdapter>(), parent)
{
}

} // namespace lwpe_gui::steam
