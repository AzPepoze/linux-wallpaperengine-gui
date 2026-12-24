#include "SteamConstants.h"
#include "SteamQueryOptions.h"
#include "SteamItemMapper.h"
#include "SteamItemMapper.h"
#include "SteamQueryRunner.h"
#include "SteamworksAdapter.h"

#include <QElapsedTimer>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QTest>

#include <algorithm>
#include <optional>
#include "../test_main.h"

using namespace lwpe_gui::steam;

namespace {

const quint64 kKnownItemId = 3287654481ULL;
const char *const kWebApiUrl = "https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/";
const int kWaitMs = 60000;
const int kPollMs = 20;
const int kCurlTimeoutMs = 40000;

template <typename Predicate> bool pumpUntil(SteamworksAdapter &adapter, Predicate done) {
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

QString webApiTitle(quint64 id) {
    const QStringList args{
        QStringLiteral("-sS"),
        QStringLiteral("--max-time"),
        QStringLiteral("30"),
        QStringLiteral("--form-string"),
        QStringLiteral("itemcount=1"),
        QStringLiteral("--form-string"),
        QStringLiteral("publishedfileids[0]=%1").arg(id),
        QString::fromLatin1(kWebApiUrl),
    };
    QProcess curl;
    curl.start(QStringLiteral("curl"), args);
    if (!curl.waitForFinished(kCurlTimeoutMs)) {
        return {};
    }
    const QJsonArray details = QJsonDocument::fromJson(curl.readAllStandardOutput())
                                   .object()
                                   .value(QStringLiteral("response"))
                                   .toObject()
                                   .value(QStringLiteral("publishedfiledetails"))
                                   .toArray();
    if (details.isEmpty()) {
        return {};
    }
    return details.first().toObject().value(QStringLiteral("title")).toString();
}

} // namespace

class TstSteamLive : public QObject {
    Q_OBJECT

  private slots:
    void liveQueryAndItemMatchWebApi() {
        if (qEnvironmentVariable("STEAM_LIVE") != QLatin1String("1")) {
            QSKIP("Set STEAM_LIVE=1 to talk to the running Steam client");
        }

        SteamworksAdapter adapter;
        QVERIFY2(adapter.initialize(kWallpaperEngineAppId), qPrintable(adapter.unavailableReason()));

        std::optional<SteamResult<SteamPage>> page;
        adapter.getAllItems(SteamQuery{}, [&page](SteamResult<SteamPage> result) { page = result; });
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
        const SteamItem &known = *item->value;
        qInfo("known item desc=%lld chars tags=%lld owner=%llu subs=%llu favs=%llu size preview=%s",
              static_cast<long long>(known.description.size()), static_cast<long long>(known.tags.size()),
              static_cast<unsigned long long>(known.ownerSteamId),
              static_cast<unsigned long long>(known.numSubscriptions),
              static_cast<unsigned long long>(known.numFavorites), qPrintable(known.previewUrl));
        QVERIFY(!known.description.isEmpty());
        QVERIFY(!known.tags.isEmpty());
        QVERIFY(known.ownerSteamId > 0);
    }

    void liveSortedQueryFillsItemFields() {
        if (qEnvironmentVariable("STEAM_LIVE") != QLatin1String("1")) {
            QSKIP("Set STEAM_LIVE=1 to talk to the running Steam client");
        }

        SteamworksAdapter adapter;
        QVERIFY2(adapter.initialize(kWallpaperEngineAppId), qPrintable(adapter.unavailableReason()));

        const QVariantMap raw{
            {QStringLiteral("page"), 1},
            {QStringLiteral("numperpage"), 50},
            {QStringLiteral("query_type"), 13},
            {QStringLiteral("item_type"), 13},
        };
        std::optional<SteamResult<SteamPage>> page;
        runSteamQuery(adapter, parseQueryOptions(raw),
                      [&page](SteamResult<SteamPage> result) { page = std::move(result); });
        QVERIFY(pumpUntil(adapter, [&page] { return page.has_value(); }));
        QVERIFY2(page->ok(), qPrintable(page->error));
        QVERIFY2(!page->value.items.isEmpty(), "sorted query returned 0 items");
        qInfo("sorted page 1: %lld items, %llu total results", static_cast<long long>(page->value.items.size()),
              static_cast<unsigned long long>(page->value.totalResults));

        const SteamItem &first = page->value.items.first();
        for (int i = 0; i < 3 && i < page->value.items.size(); ++i) {
            const SteamItem &item = page->value.items.at(i);
            qInfo("item %d id=%llu title=[%s] author=%llu desc=%lld chars tags=%s created=%lld updated=%lld "
                  "subs=%llu favs=%llu views=%llu size=%llu votes=%llu preview=%s",
                  i, static_cast<unsigned long long>(item.publishedFileId), qPrintable(item.title),
                  static_cast<unsigned long long>(item.ownerSteamId), static_cast<long long>(item.description.size()),
                  qPrintable(item.tags.join(QLatin1Char(','))), static_cast<long long>(item.timeCreated),
                  static_cast<long long>(item.timeUpdated), static_cast<unsigned long long>(item.numSubscriptions),
                  static_cast<unsigned long long>(item.numFavorites),
                  static_cast<unsigned long long>(item.numUniqueWebsiteViews),
                  static_cast<unsigned long long>(item.fileSize), static_cast<unsigned long long>(item.numUpvotes),
                  qPrintable(item.previewUrl));
        }

        QVERIFY(!first.title.isEmpty());
        const bool anyDescription = std::any_of(page->value.items.cbegin(), page->value.items.cend(),
                                                [](const SteamItem &item) { return !item.description.isEmpty(); });
        QVERIFY2(anyDescription, "no item in the sorted page has a description");
        QVERIFY(!first.tags.isEmpty());
        QVERIFY(!first.previewUrl.isEmpty());
        QVERIFY(first.timeCreated > 0);
        QVERIFY(first.timeUpdated > 0);
        QVERIFY(first.ownerSteamId > 0);
        const bool anySubscriptions = std::any_of(page->value.items.cbegin(), page->value.items.cend(),
                                                  [](const SteamItem &item) { return item.numSubscriptions > 0; });
        QVERIFY2(anySubscriptions, "no item in the sorted page has subscriptions");
        const bool anyFileSize = std::any_of(page->value.items.cbegin(), page->value.items.cend(),
                                             [](const SteamItem &item) { return item.fileSize > 0; });
        QVERIFY2(anyFileSize, "no item in the sorted page has a file size");
        const QVariantMap uiFirst = toUiItem(first);
        QCOMPARE(uiFirst.value(QStringLiteral("creator")).toString(), QString::number(first.ownerSteamId));
        QCOMPARE(uiFirst.value(QStringLiteral("file_size")).toULongLong(), first.fileSize);
        QCOMPARE(uiFirst.value(QStringLiteral("title")).toString(), first.title);
        QCOMPARE(uiFirst.value(QStringLiteral("description")).toString(), first.description);
    }
    void liveSequentialPagesSucceed() {
        if (qEnvironmentVariable("STEAM_LIVE") != QLatin1String("1")) {
            QSKIP("Set STEAM_LIVE=1 to talk to the running Steam client");
        }

        SteamworksAdapter adapter;
        QVERIFY2(adapter.initialize(kWallpaperEngineAppId), qPrintable(adapter.unavailableReason()));

        for (const int pageNumber : {1, 2, 1, 2}) {
            const QVariantMap raw{
                {QStringLiteral("page"), pageNumber},
                {QStringLiteral("numperpage"), 50},
                {QStringLiteral("query_type"), 0},
                {QStringLiteral("item_type"), 13},
            };
            std::optional<SteamResult<SteamPage>> result;
            runSteamQuery(adapter, parseQueryOptions(raw),
                          [&result](SteamResult<SteamPage> page) { result = std::move(page); });
            QVERIFY(pumpUntil(adapter, [&result] { return result.has_value(); }));
            QVERIFY2(result->ok(), qPrintable(result->error));
            QVERIFY2(!result->value.items.isEmpty(), "runner page returned 0 items");
            QVERIFY(result->value.totalResults > 0);
            qInfo("sequential page %d: %lld items, %llu total", pageNumber,
                  static_cast<long long>(result->value.items.size()),
                  static_cast<unsigned long long>(result->value.totalResults));
        }
    }
};
LWPE_GUI_REGISTER_TEST(TstSteamLive)
#include "tst_steam_live.moc"
