#include "backend_client.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QTemporaryDir>
#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

constexpr int kWaitMs = 3000;
constexpr int kSplitGapMs = 50;

} // namespace

// ============================
// Tests
// ============================

class TstBackendClient : public QObject {
    Q_OBJECT

  private slots:
    void pingRoundTripWithSplitReply();
    void emitsEventForLineWithoutId();
    void previewUrlConvertsWallpaperScheme();
};

void TstBackendClient::pingRoundTripWithSplitReply() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    QLocalServer server;
    QVERIFY(server.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(server.fullServerName());
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(server.waitForNewConnection(kWaitMs));
    QLocalSocket *peer = server.nextPendingConnection();
    QVERIFY(peer);

    bool called = false;
    bool ok = false;
    QString error = QStringLiteral("unset");
    client.call(QStringLiteral("ping"), {}, [&](QJsonValue result, QString callbackError) {
        called = true;
        ok = result.toObject().value(QStringLiteral("ok")).toBool();
        error = callbackError;
    });

    QVERIFY(QTest::qWaitFor([&] { return peer->canReadLine(); }, kWaitMs));
    const QJsonObject request = QJsonDocument::fromJson(peer->readLine()).object();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("ping"));

    const QJsonObject response{
        {QStringLiteral("id"), request.value(QStringLiteral("id")).toInt()},
        {QStringLiteral("result"), QJsonObject{{QStringLiteral("ok"), true}}},
    };
    const QByteArray line = QJsonDocument(response).toJson(QJsonDocument::Compact) + '\n';
    const qsizetype split = line.size() / 2;

    peer->write(line.left(split));
    QVERIFY(peer->waitForBytesWritten(kWaitMs));
    QTest::qWait(kSplitGapMs);
    peer->write(line.mid(split));
    QVERIFY(peer->waitForBytesWritten(kWaitMs));

    QVERIFY(QTest::qWaitFor([&] { return called; }, kWaitMs));
    QVERIFY(error.isEmpty());
    QVERIFY(ok);
}

void TstBackendClient::emitsEventForLineWithoutId() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    QLocalServer server;
    QVERIFY(server.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(server.fullServerName());
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(server.waitForNewConnection(kWaitMs));
    QLocalSocket *peer = server.nextPendingConnection();
    QVERIFY(peer);

    QString method;
    bool fired = false;
    QObject::connect(&client, &BackendClient::backendEvent, &client, [&](QString eventMethod, QJsonValue) {
        method = eventMethod;
        fired = true;
    });

    peer->write("{\"method\":\"log\",\"params\":{}}\n");
    QVERIFY(peer->waitForBytesWritten(kWaitMs));

    QVERIFY(QTest::qWaitFor([&] { return fired; }, kWaitMs));
    QCOMPARE(method, QStringLiteral("log"));
}

void TstBackendClient::previewUrlConvertsWallpaperScheme() {
    QCOMPARE(BackendClient::previewUrl(QStringLiteral("wallpaper:///tmp/a b.png")),
             QStringLiteral("file:///tmp/a%20b.png"));
    QCOMPARE(BackendClient::previewUrl(QString()), QString());
}

LWPE_GUI_REGISTER_TEST(TstBackendClient)
#include "tst_backend_client.moc"
