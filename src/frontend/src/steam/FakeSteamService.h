#pragma once

#include "AdapterSteamService.h"

namespace lwpe_gui::steam {

class FakeSteamService final : public AdapterSteamService
{
    Q_OBJECT

public:
    explicit FakeSteamService(QObject* parent = nullptr);
};

} // namespace lwpe_gui::steam
