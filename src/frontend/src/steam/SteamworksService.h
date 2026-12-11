#pragma once

#include "AdapterSteamService.h"

namespace lwpe_gui::steam {

class SteamworksService final : public AdapterSteamService
{
    Q_OBJECT

public:
    explicit SteamworksService(QObject* parent = nullptr);
};

} // namespace lwpe_gui::steam
