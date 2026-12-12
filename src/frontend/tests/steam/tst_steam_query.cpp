#include "AdapterSteamService.h"
#include "FakeAdapter.h"

#include <QSignalSpy>
#include <QTest>
#include <QVariantMap>

#include <memory>
#include "../test_main.h"

using namespace lwpe_gui::steam;

namespace {

constexpr char kEmptyCannedJson[] = R"({"items":[],"subscriptions":[]})";
constexpr quint32 kTypeFirst = 2;
constexpr quint32 kItemFirst = 0;
constexpr int kSteamPage = 50;
constexpr int kInitTimeoutMs = 5000;

QList<SteamItem> makeItems(quint64 firstId, int count) {
    QList<SteamItem> items;
    for (int i = 0; i < count; ++i) {
        SteamItem item;
        item.publishedFileId = firstId + static_cast<quint64>(i);
        items.append(item);
    }
    return items;
}

QString callLine(int page, quint32 queryType, quint32 itemType) {
    return QStringLiteral("query page=%1 type=%2 item=%3").arg(page).arg(queryType).arg(itemType);
}

std::unique_ptr<AdapterSteamService> makeService(FakeAdapter **adapterOut) {
    auto adapter = std::make_unique<FakeAdapter>(QByteArray(kEmptyCannedJson));
    *adapterOut = adapter.get();
    auto service = std::make_unique<AdapterSteamService>(std::move(adapter));
    [[maybe_unused]] const bool ready = QTest::qWaitFor([&service] { return service->available(); }, kInitTimeoutMs);
    return service;
}

} // namespace

class TstSteamQuery : public QObject {
    Q_OBJECT

  private slots:
    void fallbackOrderStopsAtFirstHit() {
        FakeAdapter *adapter = nullptr;
        auto service = makeService(&adapter);
        adapter->setQueryHandler([](const SteamQuery &q) {
            if (q.queryType == kTypeFirst && q.itemType == kItemFirst) {
                return okResult(SteamPage{makeItems(1, 5), 5});
            }
            return okResult(SteamPage{});
        });
        QSignalSpy spy(service.get(), &SteamService::requestFinished);

        service->query(QVariantMap{});

        QCOMPARE(adapter->callLog(), (QStringList{
                                         callLine(1, 13, 13),
                                         callLine(1, 13, 0),
                                         callLine(1, 1, 13),
                                         callLine(1, 1, 0),
                                         callLine(1, 2, 13),
                                         callLine(1, 2, 0),
                                     }));
        QCOMPARE(spy.count(), 1);
        const QVariantMap result = spy.at(0).at(1).toMap();
        QCOMPARE(result.value("items").toList().size(), 5);
        QCOMPARE(result.value("total").toULongLong(), 5ULL);
    }

    void mergesSteamPagesIntoOneFrontendPage() {
        FakeAdapter *adapter = nullptr;
        auto service = makeService(&adapter);
        adapter->setQueryHandler([](const SteamQuery &q) {
            if (q.queryType != kTypeFirst || q.itemType != kItemFirst) {
                return okResult(SteamPage{});
            }
            const quint64 first = 1 + static_cast<quint64>(q.page - 1) * kSteamPage;
            return okResult(SteamPage{makeItems(first, kSteamPage), 120});
        });
        QSignalSpy spy(service.get(), &SteamService::requestFinished);

        QVariantMap options;
        options.insert("numperpage", 100);
        service->query(options);

        const QStringList log = adapter->callLog();
        QCOMPARE(log.last(), callLine(2, kTypeFirst, kItemFirst));
        const QVariantMap result = spy.at(0).at(1).toMap();
        const QVariantList items = result.value("items").toList();
        QCOMPARE(items.size(), 100);
        QCOMPARE(items.first().toMap().value("publishedfileid").toString(), QStringLiteral("1"));
        QCOMPARE(items.last().toMap().value("publishedfileid").toString(), QStringLiteral("100"));
        QCOMPARE(result.value("total").toULongLong(), 120ULL);
    }

    void stopsExtraPagesWhenTotalReached() {
        FakeAdapter *adapter = nullptr;
        auto service = makeService(&adapter);
        adapter->setQueryHandler([](const SteamQuery &q) {
            if (q.queryType == kTypeFirst && q.itemType == kItemFirst) {
                return okResult(SteamPage{makeItems(1, kSteamPage), kSteamPage});
            }
            return okResult(SteamPage{});
        });
        QSignalSpy spy(service.get(), &SteamService::requestFinished);

        QVariantMap options;
        options.insert("numperpage", 100);
        service->query(options);

        QCOMPARE(adapter->callLog().size(), 6);
        QCOMPARE(spy.at(0).at(1).toMap().value("items").toList().size(), kSteamPage);
    }

    void frontendPageOffsetsSteamPage() {
        FakeAdapter *adapter = nullptr;
        auto service = makeService(&adapter);
        adapter->setQueryHandler([](const SteamQuery &) { return okResult(SteamPage{}); });
        QSignalSpy spy(service.get(), &SteamService::requestFinished);

        QVariantMap options;
        options.insert("page", 3);
        service->query(options);

        QCOMPARE(adapter->callLog().first(), callLine(3, 13, 13));
    }

    void failedAttemptIsSkipped() {
        FakeAdapter *adapter = nullptr;
        auto service = makeService(&adapter);
        adapter->setQueryHandler([](const SteamQuery &q) {
            if (q.queryType == 13 && q.itemType == 13) {
                return failedResult<SteamPage>(QStringLiteral("boom"));
            }
            if (q.queryType == 13 && q.itemType == 0) {
                return okResult(SteamPage{makeItems(7, 3), 3});
            }
            return okResult(SteamPage{});
        });
        QSignalSpy spy(service.get(), &SteamService::requestFinished);

        service->query(QVariantMap{});

        QCOMPARE(adapter->callLog().size(), 2);
        QCOMPARE(spy.at(0).at(1).toMap().value("items").toList().size(), 3);
    }

    void allAttemptsFailPropagatesError() {
        FakeAdapter *adapter = nullptr;
        auto service = makeService(&adapter);
        adapter->setQueryHandler([](const SteamQuery &) {
            return failedResult<SteamPage>(QStringLiteral("Steam query failed with result 3"));
        });
        QSignalSpy spy(service.get(), &SteamService::requestFinished);

        service->query(QVariantMap{});

        QCOMPARE(spy.count(), 1);
        QVERIFY(spy.at(0).at(1).isNull() || spy.at(0).at(1).toMap().isEmpty());
        QCOMPARE(spy.at(0).at(2).toString(), QStringLiteral("Steam query failed with result 3"));
        QCOMPARE(adapter->callLog().size(), 8);
    }

    void mapperCarriesSidebarFields() {
        FakeAdapter *adapter = nullptr;
        auto service = makeService(&adapter);
        adapter->setQueryHandler([](const SteamQuery &) {
            QList<SteamItem> items = makeItems(7, 1);
            SteamItem &item = items.first();
            item.title = QStringLiteral("Sidebar Title");
            item.description = QStringLiteral("Sidebar description");
            item.previewUrl = QStringLiteral("https://example.invalid/p.jpg");
            item.ownerSteamId = 987654321ULL;
            item.tags = {QStringLiteral("Anime"), QStringLiteral("Scene")};
            item.timeCreated = 1700000000;
            item.timeUpdated = 1710000000;
            item.numSubscriptions = 5;
            item.numFavorites = 9;
            item.numUniqueWebsiteViews = 11;
            item.fileSize = 1234567;
            item.numUpvotes = 42;
            return okResult(SteamPage{items, 1, {}});
        });
        QSignalSpy spy(service.get(), &SteamService::requestFinished);

        service->query(QVariantMap{});

        QCOMPARE(spy.at(0).at(2).toString(), QString());
        const QVariantMap item = spy.at(0).at(1).toMap().value("items").toList().first().toMap();
        QCOMPARE(item.value("creator").toString(), QStringLiteral("987654321"));
        QCOMPARE(item.value("file_size").toULongLong(), 1234567ULL);
        QCOMPARE(item.value("numUpvotes").toULongLong(), 42ULL);
        QCOMPARE(item.value("description").toString(), QStringLiteral("Sidebar description"));
        QCOMPARE(item.value("tags").toStringList().size(), 2);
        QCOMPARE(item.value("time_created").toLongLong(), 1700000000LL);
        QCOMPARE(item.value("time_updated").toLongLong(), 1710000000LL);
    }

    void emptyPageWithTotalFallsBack() {
        FakeAdapter *adapter = nullptr;
        auto service = makeService(&adapter);
        adapter->setQueryHandler([](const SteamQuery &q) {
            if (q.queryType == 13 && q.itemType == 13) {
                return okResult(SteamPage{{}, 1981680});
            }
            if (q.queryType == 13 && q.itemType == 0) {
                return okResult(SteamPage{makeItems(7, 3), 3});
            }
            return okResult(SteamPage{});
        });
        QSignalSpy spy(service.get(), &SteamService::requestFinished);

        service->query(QVariantMap{});

        QCOMPARE(adapter->callLog().size(), 2);
        QCOMPARE(spy.at(0).at(1).toMap().value("items").toList().size(), 3);
    }
};

LWPE_GUI_REGISTER_TEST(TstSteamQuery)
#include "tst_steam_query.moc"
