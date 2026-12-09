#include "SteamConstants.h"
#include "SteamworksAdapter.h"

#include <QElapsedTimer>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QTest>

#include <optional>
#include "../test_main.h"

using namespace wpe::steam;

namespace {

    const quint64 kKnownItemId = 3287654481ULL;
    const char* const kWebApiUrl = "https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/";
    const int kWaitMs = 60000;
    const int kPollMs = 20;
    const int kCurlTimeoutMs = 40000;

    template <typename Predicate>
    bool pumpUntil(SteamworksAdapter& adapter, Predicate done)
    {
        QElapsedTimer timer;
        timer.start();
        while (!done()) {
            if (timer.elapsed() > kWaitMs) {
                return false;
            }
            adapter.pumpCallbacks();
            QTest::qWait(kPollMs);
        }
        return true;
    }

    QString webApiTitle(quint64 id)
    {
        const QStringList args {
            QStringLiteral("-sS"),
            QStringLiteral("--max-time"), QStringLiteral("30"),
            QStringLiteral("--form-string"), QStringLiteral("itemcount=1"),
            QStringLiteral("--form-string"), QStringLiteral("publishedfileids[0]=%1").arg(id),
            QString::fromLatin1(kWebApiUrl),
        };
        QProcess curl;
        curl.start(QStringLiteral("curl"), args);
        if (!curl.waitForFinished(kCurlTimeoutMs)) {
            return { };
        }
        const QJsonArray details = QJsonDocument::fromJson(curl.readAllStandardOutput())
                                       .object()
                                       .value(QStringLiteral("response"))
                                       .toObject()
                                       .value(QStringLiteral("publishedfiledetails"))
                                       .toArray();
        if (details.isEmpty()) {
            return { };
        }
        return details.first().toObject().value(QStringLiteral("title")).toString();
    }

} // namespace

class TstSteamLive : public QObject
{
    Q_OBJECT

private slots:
    void liveQueryAndItemMatchWebApi()
    {
        if (qEnvironmentVariable("STEAM_LIVE") != QLatin1String("1")) {
            QSKIP("Set STEAM_LIVE=1 to talk to the running Steam client");
        }

        SteamworksAdapter adapter;
        QVERIFY2(adapter.initialize(kWallpaperEngineAppId), qPrintable(adapter.unavailableReason()));

        std::optional<SteamResult<SteamPage>> page;
        adapter.getAllItems(SteamQuery { }, [&page](SteamResult<SteamPage> result) { page = result; });
        QVERIFY(pumpUntil(adapter, [&page] { return page.has_value(); }));
        QVERIFY2(page->ok(), qPrintable(page->error));
        QVERIFY(!page->value.items.isEmpty());
        qInfo("page 1: %lld items, %llu total results", static_cast<long long>(page->value.items.size()),
            static_cast<unsigned long long>(page->value.totalResults));

        std::optional<SteamResult<std::optional<SteamItem>>> item;
        adapter.getItem(kKnownItemId, [&item](SteamResult<std::optional<SteamItem>> result) { item = result; });
        QVERIFY(pumpUntil(adapter, [&item] { return item.has_value(); }));
        QVERIFY2(item->ok(), qPrintable(item->error));
        QVERIFY(item->value.has_value());

        const QString title = item->value->title;
        QVERIFY(!title.isEmpty());
        const QString expected = webApiTitle(kKnownItemId);
        QVERIFY2(!expected.isEmpty(), "public web API returned no title");
        qInfo("item %llu title: %s", static_cast<unsigned long long>(kKnownItemId), qPrintable(title));
        QCOMPARE(title, expected);
    }
};

WPE_REGISTER_TEST(TstSteamLive)
#include "tst_steam_live.moc"
