#include "AdapterSteamService.h"
#include "FakeAdapter.h"

#include <QSignalSpy>
#include <QTest>

#include <memory>
#include "../test_main.h"

using namespace lwpe_gui::steam;

namespace {

constexpr char kCannedJson[] = R"({
    "items": [{"publishedFileId": "42", "title": "Known", "tags": ["Anime"]}],
    "subscriptions": [{"fileId": "42", "state": 1}]
})";
constexpr char kMissingLibReason[] = "libsteam_api.so not found (looked in: /opt/steam/lib)";
constexpr int kIdleTimeoutMs = 3000;

} // namespace

class TstSteamService : public QObject {
    Q_OBJECT

  private slots:
    void unsubscribeEmitsKillBeforeUnsubscribing() {
        auto adapter = std::make_unique<FakeAdapter>(QByteArray(kCannedJson));
        FakeAdapter *raw = adapter.get();
        AdapterSteamService service(std::move(adapter));
        QTRY_VERIFY_WITH_TIMEOUT(service.available(), kIdleTimeoutMs);
        bool unsubscribedBeforeKill = true;
        bool killSeen = false;
        QObject::connect(&service, &SteamService::killWallpaperRequested, [&](const QString &fileId) {
            killSeen = true;
            unsubscribedBeforeKill = raw->callLog().contains(QStringLiteral("unsubscribe 42"));
            QCOMPARE(fileId, QStringLiteral("42"));
        });

        service.unsubscribe(QStringLiteral("42"));

        QVERIFY(killSeen);
        QVERIFY(!unsubscribedBeforeKill);
        QVERIFY(raw->callLog().contains(QStringLiteral("unsubscribe 42")));
    }

    void pumpRunsOnlyWhileRequestIsPending() {
        auto adapter = std::make_unique<FakeAdapter>(QByteArray(kCannedJson));
        FakeAdapter *raw = adapter.get();
        raw->setDeferred(true);
        AdapterSteamService service(std::move(adapter));
        QTRY_VERIFY_WITH_TIMEOUT(service.available(), kIdleTimeoutMs);
        QSignalSpy spy(&service, &SteamService::requestFinished);

        QVERIFY(!service.isPumping());
        service.getItem(QStringLiteral("42"));
        QVERIFY(service.isPumping());

        raw->flush();
        QCOMPARE(spy.count(), 1);
        QVERIFY(!service.isPumping());
    }

    void pumpStopsWhenNoDownloadsAfterSubscribe() {
        auto adapter = std::make_unique<FakeAdapter>(QByteArray(kCannedJson));
        AdapterSteamService service(std::move(adapter));
        QTRY_VERIFY_WITH_TIMEOUT(service.available(), kIdleTimeoutMs);

        service.subscribe(QStringLiteral("42"));
        QVERIFY(service.isPumping());

        QTRY_VERIFY_WITH_TIMEOUT(!service.isPumping(), kIdleTimeoutMs);
    }

    void subscribeStartsDownloadOnSuccess() {
        auto adapter = std::make_unique<FakeAdapter>(QByteArray(kCannedJson));
        FakeAdapter *raw = adapter.get();
        AdapterSteamService service(std::move(adapter));
        QTRY_VERIFY_WITH_TIMEOUT(service.available(), kIdleTimeoutMs);

        service.subscribe(QStringLiteral("42"));

        QCOMPARE(raw->downloadRequests().size(), 1);
        QCOMPARE(raw->downloadRequests().first(), quint64(42));
    }

    void subscribeFailureSkipsDownload() {
        auto adapter = std::make_unique<FakeAdapter>(QByteArray(kCannedJson));
        FakeAdapter *raw = adapter.get();
        raw->setSubscribeFailure(QStringLiteral("subscribe refused"));
        AdapterSteamService service(std::move(adapter));
        QTRY_VERIFY_WITH_TIMEOUT(service.available(), kIdleTimeoutMs);

        service.subscribe(QStringLiteral("42"));

        QVERIFY(raw->downloadRequests().isEmpty());
    }

    void missingLibraryReportsUnavailable() {
        auto adapter = std::make_unique<FakeAdapter>(QByteArray(kCannedJson));
        adapter->setInitFailure(QString::fromLatin1(kMissingLibReason));
        AdapterSteamService service(std::move(adapter));
        QSignalSpy spy(&service, &SteamService::requestFinished);

        QVERIFY(!service.available());
        QTRY_COMPARE(service.reason(), QString::fromLatin1(kMissingLibReason));

        service.isRunning();
        QCOMPARE(spy.count(), 1);
        QCOMPARE(spy.at(0).at(1).toBool(), false);
    }
};

LWPE_GUI_REGISTER_TEST(TstSteamService)
#include "tst_steam_service.moc"
