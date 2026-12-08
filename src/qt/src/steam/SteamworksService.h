#pragma once

#include "AdapterSteamService.h"

namespace wpe::steam {

class SteamworksService final : public AdapterSteamService
{
    Q_OBJECT

public:
    explicit SteamworksService(QObject* parent = nullptr);
};

} // namespace wpe::steam
