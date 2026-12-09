#pragma once

#include "SteamAdapter.h"
#include "SteamQueryOptions.h"

#include <functional>

namespace wpe::steam {

using QueryDone = std::function<void(SteamResult<SteamPage>)>;

void runSteamQuery(SteamAdapter& adapter, const SteamQueryOptions& options, QueryDone done);

} // namespace wpe::steam
