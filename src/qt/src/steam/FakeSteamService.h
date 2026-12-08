#pragma once

#include "AdapterSteamService.h"

namespace wpe::steam {

class FakeSteamService final : public AdapterSteamService
{
    Q_OBJECT

public:
    explicit FakeSteamService(QObject* parent = nullptr);
};

} // namespace wpe::steam
