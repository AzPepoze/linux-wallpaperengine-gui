#include "backend_client.h"
#include "settings_store.h"

#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStringList>
#include <QLocalServer>
#include <QLocalSocket>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

constexpr int kWaitMs = 3000;
constexpr int kQuietMs = 100;
constexpr int kPreviewTransparency = 42;
constexpr int kDefaultUiTransparency = 90;
constexpr int kLoadedTransparency = 55;
constexpr double kDefaultScrollSpeed = 1.0;
constexpr double kLoadedScrollSpeed = 1.5;
constexpr double kStoredHighScrollSpeed = 6.0;
constexpr double kStoredLowScrollSpeed = 0.1;

} // namespace

// ============================
// Helpers
// ============================

namespace {

// Minimal backend stand-in: one peer, reads one request line and writes one reply line.
class FakeBackend {
  public:
    bool listen(const QString &path) { return m_server.listen(path); }

    QString fullServerName() const { return m_server.fullServerName(); }

    bool acceptPeer() {
        if (!m_server.waitForNewConnection(kWaitMs)) {
            return false;
        }
        m_peer = m_server.nextPendingConnection();
        return m_peer != nullptr;
    }

    bool receivedAnyRequest() {
        QTest::qWait(kQuietMs);
        return m_peer && m_peer->bytesAvailable() > 0;
    }

    QJsonObject readRequest() {
        if (!m_peer || !QTest::qWaitFor([this] { return m_peer->canReadLine(); }, kWaitMs)) {
            return {};
        }
        return QJsonDocument::fromJson(m_peer->readLine()).object();
    }

    void reply(const QJsonObject &request, const QJsonObject &result) {
        const QJsonObject message{
            {QStringLiteral("id"), request.value(QStringLiteral("id"))},
            {QStringLiteral("result"), result},
        };
        m_peer->write(QJsonDocument(message).toJson(QJsonDocument::Compact) + '\n');
    }

  private:
    QLocalServer m_server;
    QLocalSocket *m_peer = nullptr;
};

} // namespace

// ============================
// Tests
// ============================

class TstSettingsStore : public QObject {
    Q_OBJECT

  private slots:
    void defaultsMatchBackendConfig();
    void setValueSendsUpdateConfig();
    void setValueSendsListFromQml();
    void scrollSpeedSetterSendsUpdateConfig();
    void scrollSpeedClampsStoredValues();
    void loadAppliesConfigOverDefaults();
    void previewChangesLocalOnly();
};

void TstSettingsStore::defaultsMatchBackendConfig() {
    BackendClient client(QStringLiteral("/nonexistent/lwpe-gui-test.sock"));
    const SettingsStore store(&client);
    QVERIFY(store.enableGridWarpAnimation());
    QVERIFY(!store.performanceMode());
    QVERIFY(!store.doubleClickApply());
    QCOMPARE(store.language(), QStringLiteral("en"));
    QCOMPARE(store.uiTransparency(), kDefaultUiTransparency);
    QVERIFY(store.transparentUi());
    QVERIFY(store.enableScrollMask());
    QCOMPARE(store.scrollSpeed(), kDefaultScrollSpeed);
}

void TstSettingsStore::setValueSendsUpdateConfig() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    FakeBackend backend;
    QVERIFY(backend.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(backend.fullServerName());
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(backend.acceptPeer());

    SettingsStore store(&client);
    QSignalSpy changed(&store, &SettingsStore::performanceModeChanged);
    QSignalSpy saved(&store, &SettingsStore::valueSaved);
    store.setPerformanceMode(true);

    const QJsonObject request = backend.readRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("update-config"));
    const QJsonObject params = request.value(QStringLiteral("params")).toObject();
    QCOMPARE(params.value(QStringLiteral("performanceMode")).toBool(), true);
    QCOMPARE(params.size(), 1);

    QCOMPARE(saved.count(), 0);
    backend.reply(request, QJsonObject{{QStringLiteral("success"), true}});
    QVERIFY(saved.wait(kWaitMs));
    QCOMPARE(saved.first().first().toString(), QStringLiteral("performanceMode"));
    QVERIFY(store.performanceMode());
    QCOMPARE(changed.count(), 1);
}

void TstSettingsStore::setValueSendsListFromQml() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    FakeBackend backend;
    QVERIFY(backend.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(backend.fullServerName());
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(backend.acceptPeer());

    SettingsStore store(&client);
    QJSEngine engine;
    QJSEngine::setObjectOwnership(&store, QJSEngine::CppOwnership);
    engine.globalObject().setProperty(QStringLiteral("store"), engine.newQObject(&store));

    const QJSValue listResult = engine.evaluate(QStringLiteral("store.setValue(\"steamPaths\", [\"/a\", \"/b\"])"));
    QVERIFY2(!listResult.isError(), qPrintable(listResult.toString()));
    const QJsonObject listRequest = backend.readRequest();
    QCOMPARE(listRequest.value(QStringLiteral("method")).toString(), QStringLiteral("update-config"));
    const QJsonObject listParams = listRequest.value(QStringLiteral("params")).toObject();
    QCOMPARE(listParams.size(), 1);
    QCOMPARE(listParams.value(QStringLiteral("steamPaths")).toArray(),
             QJsonArray({QStringLiteral("/a"), QStringLiteral("/b")}));
    backend.reply(listRequest, QJsonObject{{QStringLiteral("success"), true}});
    QCOMPARE(store.value(QStringLiteral("steamPaths")).toStringList(),
             QStringList({QStringLiteral("/a"), QStringLiteral("/b")}));

    const QJSValue objectResult = engine.evaluate(QStringLiteral("store.setValue(\"fullscreenIgnore\", {a: 1})"));
    QVERIFY2(!objectResult.isError(), qPrintable(objectResult.toString()));
    const QJsonObject objectRequest = backend.readRequest();
    const QJsonObject objectParams = objectRequest.value(QStringLiteral("params")).toObject();
    QCOMPARE(objectParams.size(), 1);
    const QJsonObject expectedObject{{QStringLiteral("a"), 1}};
    QCOMPARE(objectParams.value(QStringLiteral("fullscreenIgnore")).toObject(), expectedObject);
    backend.reply(objectRequest, QJsonObject{{QStringLiteral("success"), true}});

    const QJSValue numberResult = engine.evaluate(QStringLiteral("store.setValue(\"uiTransparency\", 42)"));
    QVERIFY2(!numberResult.isError(), qPrintable(numberResult.toString()));
    const QJsonObject numberRequest = backend.readRequest();
    const QJsonObject numberParams = numberRequest.value(QStringLiteral("params")).toObject();
    QCOMPARE(numberParams.size(), 1);
    QCOMPARE(numberParams.value(QStringLiteral("uiTransparency")).toInt(), 42);
    backend.reply(numberRequest, QJsonObject{{QStringLiteral("success"), true}});
    QCOMPARE(store.uiTransparency(), 42);
}

void TstSettingsStore::scrollSpeedSetterSendsUpdateConfig() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    FakeBackend backend;
    QVERIFY(backend.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(backend.fullServerName());
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(backend.acceptPeer());

    SettingsStore store(&client);
    QSignalSpy changed(&store, &SettingsStore::scrollSpeedChanged);
    store.setScrollSpeed(kLoadedScrollSpeed);

    const QJsonObject request = backend.readRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("update-config"));
    const QJsonObject params = request.value(QStringLiteral("params")).toObject();
    QCOMPARE(params.value(QStringLiteral("scrollSpeed")).toDouble(), kLoadedScrollSpeed);
    QCOMPARE(params.size(), 1);

    backend.reply(request, QJsonObject{{QStringLiteral("success"), true}});
    QCOMPARE(store.scrollSpeed(), kLoadedScrollSpeed);
    QCOMPARE(changed.count(), 1);
}

void TstSettingsStore::scrollSpeedClampsStoredValues() {
    BackendClient client(QStringLiteral("/nonexistent/lwpe-gui-test.sock"));
    SettingsStore store(&client);

    store.setValue(QStringLiteral("scrollSpeed"), kStoredHighScrollSpeed);
    QCOMPARE(store.scrollSpeed(), kScrollSpeedMax);

    store.setValue(QStringLiteral("scrollSpeed"), kStoredLowScrollSpeed);
    QCOMPARE(store.scrollSpeed(), kScrollSpeedMin);
}

void TstSettingsStore::loadAppliesConfigOverDefaults() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    FakeBackend backend;
    QVERIFY(backend.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(backend.fullServerName());
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(backend.acceptPeer());

    SettingsStore store(&client);
    QSignalSpy loaded(&store, &SettingsStore::loaded);
    store.load();

    const QJsonObject request = backend.readRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("get-config"));
    backend.reply(request, QJsonObject{
                               {QStringLiteral("success"), true},
                               {QStringLiteral("enableScrollMask"), true},
                               {QStringLiteral("language"), QStringLiteral("ru")},
                               {QStringLiteral("uiTransparency"), kLoadedTransparency},
                               {QStringLiteral("scrollSpeed"), kLoadedScrollSpeed},
                           });
    QVERIFY(QTest::qWaitFor([&] { return loaded.count() == 1; }, kWaitMs));

    QVERIFY(store.enableScrollMask());
    QCOMPARE(store.language(), QStringLiteral("ru"));
    QCOMPARE(store.uiTransparency(), kLoadedTransparency);
    QCOMPARE(store.scrollSpeed(), kLoadedScrollSpeed);
    QVERIFY(store.enableGridWarpAnimation());
    QVERIFY(!store.value(QStringLiteral("success")).isValid());
}

void TstSettingsStore::previewChangesLocalOnly() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    FakeBackend backend;
    QVERIFY(backend.listen(dir.filePath(QStringLiteral("backend.sock"))));

    BackendClient client(backend.fullServerName());
    QVERIFY(QTest::qWaitFor([&] { return client.isConnected(); }, kWaitMs));
    QVERIFY(backend.acceptPeer());

    SettingsStore store(&client);
    QSignalSpy changed(&store, &SettingsStore::uiTransparencyChanged);
    store.preview(QStringLiteral("uiTransparency"), kPreviewTransparency);
    QCOMPARE(store.uiTransparency(), kPreviewTransparency);
    QCOMPARE(changed.count(), 1);
    QVERIFY(!backend.receivedAnyRequest());

    store.setValue(QStringLiteral("uiTransparency"), kPreviewTransparency);
    const QJsonObject request = backend.readRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("update-config"));
    QCOMPARE(request.value(QStringLiteral("params")).toObject().value(QStringLiteral("uiTransparency")).toInt(),
             kPreviewTransparency);
}

LWPE_GUI_REGISTER_TEST(TstSettingsStore)
#include "tst_settings_store.moc"
