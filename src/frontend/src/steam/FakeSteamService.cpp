#include "FakeSteamService.h"

#include "FakeAdapter.h"
#include "SteamLogging.h"

#include <QFile>
#include <QIODevice>

static void initSteamResources() { Q_INIT_RESOURCE(steam_resources); }

namespace lwpe_gui::steam {

namespace {

    constexpr char kCannedItemsPath[] = ":/steam/resources/canned_items.json";

} // namespace

static QByteArray readCannedItems()
{
    initSteamResources();
    QFile file(QString::fromLatin1(kCannedItemsPath));
    if (!file.open(QIODevice::ReadOnly)) {
        qCWarning(lcSteam) << "Canned Steam data not found:" << kCannedItemsPath;
        return {};
    }
    return file.readAll();
}

FakeSteamService::FakeSteamService(QObject* parent)
    : AdapterSteamService(std::make_unique<FakeAdapter>(readCannedItems()), parent)
{
}

} // namespace lwpe_gui::steam
