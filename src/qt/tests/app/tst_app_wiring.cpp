#include "app_services.h"
#include "fake_backend.h"
#include "home_fixture.h"
#include "FakeSteamService.h"
#include "wallpaper_folder_watcher.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QSignalSpy>
#include <QElapsedTimer>
#include <QHash>
#include <QJsonArray>
#include <QJsonObject>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QSettings>
#include <QSet>
#include <QTemporaryDir>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>
#include <QVariant>

#include <cstdio>
#include <functional>
#include <memory>

// ============================
// Config
// ============================

namespace {

constexpr char kRootModule[] = "Wpe.App";
constexpr char kRootComponent[] = "Main";
constexpr char kLayoutModule[] = "Wpe.Layout";
constexpr char kNavigationType[] = "Navigation";
constexpr char kAppModule[] = "Wpe.App";
constexpr char kWallpapersType[] = "Wallpapers";
constexpr char kLibraryType[] = "FilterModel";
constexpr char kWorkshopLibraryType[] = "WorkshopFilterModel";
constexpr char kI18nType[] = "I18n";
constexpr char kSettingsType[] = "SettingsStore";
constexpr char kSteamType[] = "SteamService";
constexpr char kConnectedText[] = "Connected";
constexpr char kDisconnectedText[] = "Disconnected";
constexpr char kShotDirEnv[] = "WPE_APP_SHOT_DIR";
constexpr int kThumbSize = 340;
constexpr int kViewSettleMs = 1500;
constexpr int kStartupPumpMs = 1000;
constexpr int kPumpSliceMs = 10;
constexpr int kRequestTimeoutMs = 3000;
constexpr char kToggleMethod[] = "toggle-autostart";
constexpr char kPreviewGeometry[] = "0x0x1280x720";
constexpr char kPreviewFolderId[] = "local-alpha";
const QStringList kViews{QStringLiteral("wallpapers"), QStringLiteral("workshop"), QStringLiteral("logs"),
                         QStringLiteral("settings")};

} // namespace

// ============================
// State
// ============================

namespace {

QStringList gQmlWarnings;
QString gWorkshopPath;

}

// ============================
// Helpers
// ============================

namespace {

void recordQmlWarnings(QtMsgType type, const QMessageLogContext &context, const QString &message) {
    const bool qmlCategory = QLatin1StringView(context.category).startsWith(QLatin1StringView("qt.qml"));
    const bool qmlText = message.contains(QLatin1StringView("QML")) || message.contains(QLatin1StringView(".qml"));
    if (type != QtDebugMsg && type != QtInfoMsg && (qmlCategory || qmlText)) {
        gQmlWarnings << message;
    }
    std::fprintf(stderr, "%s\n", qPrintable(message));
}

QJsonObject successWith(const QString &key, const QJsonValue &value) {
    return QJsonObject{{QStringLiteral("success"), true}, {key, value}};
}

QJsonValue resultFor(const QString &method) {
    static const QHash<QString, QJsonValue> results{
        {QStringLiteral("get-config"), QJsonObject{{QStringLiteral("volume"), 100},
                                                    {QStringLiteral("uiTransparency"), 80}}},
        {QStringLiteral("load-wallpapers"),
         QJsonObject{{QStringLiteral("wallpapers"), home_fixture::cannedWallpapers()},
                     {QStringLiteral("workshopPathValid"), true},
                     {QStringLiteral("wallpaperEnginePathValid"), true}}},
        {QStringLiteral("get-startup-problems"), QJsonArray{}},
        {QStringLiteral("get-wallpaper-base-path"),
         gWorkshopPath.isEmpty() ? QJsonValue(QStringLiteral("/canned/workshop")) : QJsonValue(gWorkshopPath)},
        {QStringLiteral("get-assets-base-path"), QStringLiteral("/canned/assets")},
        {QStringLiteral("get-screens"), successWith(QStringLiteral("screens"), QJsonArray{})},
        {QStringLiteral("get-installed-filters"), successWith(QStringLiteral("filters"), QJsonObject{})},
        {QStringLiteral("get-workshop-filters"), successWith(QStringLiteral("filters"), QJsonObject{})},
        {QStringLiteral("get-playlists"), successWith(QStringLiteral("playlists"), QJsonArray{})},
        {QStringLiteral("get-playlist-status"), successWith(QStringLiteral("status"), QJsonObject{})},
    };
    return results.value(method, QJsonObject{{QStringLiteral("success"), true}});
}

QObject *findObjectFrom(QObject *root, const std::function<bool(QObject *)> &predicate, QSet<QObject *> &visited) {
    if (visited.contains(root)) {
        return nullptr;
    }
    visited.insert(root);
    if (predicate(root)) {
        return root;
    }
    for (QObject *child : root->children()) {
        if (QObject *found = findObjectFrom(child, predicate, visited)) {
            return found;
        }
    }
    if (auto *item = qobject_cast<QQuickItem *>(root)) {
        for (QQuickItem *child : item->childItems()) {
            if (QObject *found = findObjectFrom(child, predicate, visited)) {
                return found;
            }
        }
    }
    return nullptr;
}

QObject *findObject(QObject *root, const std::function<bool(QObject *)> &predicate) {
    QSet<QObject *> visited;
    return findObjectFrom(root, predicate, visited);
}

QObject *findViewSlot(QObject *root, const QString &view) {
    return findObject(root, [&view](QObject *object) { return object->property("view").toString() == view &&
                                                             object->metaObject()->indexOfProperty("failed") >= 0; });
}

QObject *findSettingsView(QObject *root) {
    return findObject(root, [](QObject *object) {
        return object->metaObject()->indexOfSignal("actionRequested(QString,QVariant)") >= 0;
    });
}

} // namespace

// ============================
// Test case
// ============================

class tst_AppWiring : public QObject {
    Q_OBJECT

  private:
    void pumpBackend(int ms);
    QJsonObject waitForRequest(const QString &method);
    QJsonObject waitForRequestReply(const QString &method, const QJsonValue &reply);
    QObject *waitForSettledView(const QString &view);
    void checkPageTransition(const QString &from, const QString &to);

    FakeBackend m_backend;
    QTemporaryDir m_workshopDir;
    std::unique_ptr<AppServices> m_services;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    QObject *m_root = nullptr;
    QObject *m_navigation = nullptr;
    QString m_translated;

  private slots:
    void initTestCase();
    void rootLoadsWithoutQmlWarnings();
    void backendDataReachesModels();
    void translationsResolve();
    void steamStatusFollowsService();
    void eachViewLoadsWhenActive();
    void settingsActionRequestsBackend();
    void appVersionReachesSettingsView();
    void backendObjectParamsRequest();
    void workshopTagsFollowWorkshopFilters();
    void livePreviewToggleRequestsBackend();
    void sidebarMountsOnSelection();
    void languageChangeRequestsBackendLanguage();
    void steamUnsubscribeKillsWallpaperOnBackend();
    void folderChangeReloadsWallpapers();
    void homeToSettingsPageTransition();
    void homeToLogsPageTransition();
    void noQmlWarningsAfterAllViews();
    void cleanupTestCase();
};

void tst_AppWiring::pumpBackend(int ms) {
    QElapsedTimer timer;
    timer.start();
    while (timer.elapsed() < ms) {
        if (!m_backend.hasRequest(kPumpSliceMs)) {
            continue;
        }
        const QJsonObject request = m_backend.nextRequest();
        m_backend.reply(request, resultFor(request.value(QStringLiteral("method")).toString()));
    }
}

QJsonObject tst_AppWiring::waitForRequest(const QString &method) {
    QElapsedTimer timer;
    timer.start();
    while (timer.elapsed() < kRequestTimeoutMs) {
        if (!m_backend.hasRequest(kPumpSliceMs)) {
            continue;
        }
        const QJsonObject request = m_backend.nextRequest();
        const QString requested = request.value(QStringLiteral("method")).toString();
        if (requested == method) {
            m_backend.reply(request, QJsonValue());
            return request;
        }
        m_backend.reply(request, resultFor(requested));
    }
    return {};
}

QJsonObject tst_AppWiring::waitForRequestReply(const QString &method, const QJsonValue &reply) {
    QElapsedTimer timer;
    timer.start();
    while (timer.elapsed() < kRequestTimeoutMs) {
        if (!m_backend.hasRequest(kPumpSliceMs)) {
            continue;
        }
        const QJsonObject request = m_backend.nextRequest();
        const QString requested = request.value(QStringLiteral("method")).toString();
        if (requested == method) {
            m_backend.reply(request, reply);
            return request;
        }
        m_backend.reply(request, resultFor(requested));
    }
    return {};
}

QObject *tst_AppWiring::waitForSettledView(const QString &view) {
    QObject *slot = nullptr;
    const bool settled = QTest::qWaitFor(
        [this, &view, &slot] {
            slot = findViewSlot(m_root, view);
            return slot != nullptr && slot->property("item").value<QObject *>() != nullptr &&
                   slot->property("opacity").toDouble() >= 1.0 && slot->property("scale").toDouble() >= 1.0;
        },
        kRequestTimeoutMs);
    return settled ? slot : nullptr;
}

void tst_AppWiring::checkPageTransition(const QString &from, const QString &to) {
    QVERIFY(m_navigation != nullptr);
    QMetaObject::invokeMethod(m_navigation, "setView", Q_ARG(QVariant, QVariant(from)));
    QObject *outgoing = waitForSettledView(from);
    QVERIFY2(outgoing != nullptr, qPrintable(from));

    QMetaObject::invokeMethod(m_navigation, "setView", Q_ARG(QVariant, QVariant(to)));
    QObject *incoming = findViewSlot(m_root, to);
    QVERIFY2(incoming != nullptr, qPrintable(to));
    QVERIFY2(outgoing->property("item").value<QObject *>() != nullptr, qPrintable(from));
    QVERIFY(outgoing->property("opacity").toDouble() > 0.99);
    QVERIFY(outgoing->property("scale").toDouble() > 0.99);
    QVERIFY2(incoming->property("item").value<QObject *>() != nullptr, qPrintable(to));
    QCOMPARE(incoming->property("opacity").toDouble(), 0.0);
    QCOMPARE(incoming->property("scale").toDouble(), 0.99);

    QTest::qWait(50);
    QVERIFY2(outgoing->property("item").value<QObject *>() != nullptr, qPrintable(from));
    QVERIFY(outgoing->property("opacity").toDouble() < 1.0);
    QVERIFY(outgoing->property("opacity").toDouble() > 0.0);
    QCOMPARE(incoming->property("opacity").toDouble(), 0.0);

    QTRY_VERIFY_WITH_TIMEOUT(outgoing->property("item").value<QObject *>() == nullptr, kRequestTimeoutMs);
    QTRY_COMPARE_WITH_TIMEOUT(incoming->property("opacity").toDouble(), 1.0, kRequestTimeoutMs);
    QTRY_COMPARE_WITH_TIMEOUT(incoming->property("scale").toDouble(), 1.0, kRequestTimeoutMs);
}

void tst_AppWiring::initTestCase() {
    gQmlWarnings.clear();
    QVERIFY(m_workshopDir.isValid());
    gWorkshopPath = m_workshopDir.path();
    QVERIFY(m_backend.listen());
    m_services = std::make_unique<AppServices>(m_backend.socketPath(), kThumbSize,
                                               std::make_unique<wpe::steam::FakeSteamService>());
    QVERIFY(m_backend.acceptPeer());
    qInstallMessageHandler(recordQmlWarnings);

    m_engine = std::make_unique<QQmlApplicationEngine>();
    m_services->registerSingletons(m_engine.get());
    m_engine->loadFromModule(QString::fromLatin1(kRootModule), QString::fromLatin1(kRootComponent));
    pumpBackend(kStartupPumpMs);
}

void tst_AppWiring::rootLoadsWithoutQmlWarnings() {
    QVERIFY(!m_engine->rootObjects().isEmpty());
    m_root = m_engine->rootObjects().first();
    m_navigation = m_engine->singletonInstance<QObject *>(kLayoutModule, kNavigationType);
    QVERIFY(m_navigation != nullptr);
    QCOMPARE(gQmlWarnings, QStringList{});
}

void tst_AppWiring::backendDataReachesModels() {
    QObject *wallpapers = m_engine->singletonInstance<QObject *>(kAppModule, kWallpapersType);
    QObject *library = m_engine->singletonInstance<QObject *>(kAppModule, kLibraryType);
    QObject *workshopLibrary = m_engine->singletonInstance<QObject *>(kAppModule, kWorkshopLibraryType);
    QVERIFY(wallpapers != nullptr);
    QVERIFY(library != nullptr);
    QVERIFY(workshopLibrary != nullptr);
    QTRY_COMPARE_WITH_TIMEOUT(wallpapers->property("count").toInt(), home_fixture::kWallpaperCount, kRequestTimeoutMs);
    QVERIFY(!wallpapers->property("loading").toBool());
    QCOMPARE(library->property("count").toInt(), home_fixture::kWallpaperCount);
}

void tst_AppWiring::translationsResolve() {
    QObject *i18n = m_engine->singletonInstance<QObject *>(kAppModule, kI18nType);
    QVERIFY(i18n != nullptr);
    QVERIFY(m_navigation != nullptr);
    auto translate = [i18n](const QString &key) {
        QString translated;
        QMetaObject::invokeMethod(i18n, "t", Q_RETURN_ARG(QString, translated), Q_ARG(QString, key),
                                  Q_ARG(QVariantMap, QVariantMap()));
        return translated;
    };
    m_translated = translate(QStringLiteral("topbar.connected"));
    QCOMPARE(m_translated, QString::fromLatin1(kConnectedText));
    QCOMPARE(translate(QStringLiteral("topbar.disconnected")), QString::fromLatin1(kDisconnectedText));
    const QHash<QString, QString> titles{
        {QStringLiteral("wallpapers"), QStringLiteral("Home")},
        {QStringLiteral("workshop"), QStringLiteral("Workshop")},
        {QStringLiteral("logs"), QStringLiteral("Logs")},
        {QStringLiteral("settings"), QStringLiteral("Settings")},
    };
    for (const QString &view : kViews) {
        QVariant titleKeyValue;
        QVERIFY(QMetaObject::invokeMethod(m_navigation, "titleKey", Q_RETURN_ARG(QVariant, titleKeyValue),
                                          Q_ARG(QVariant, QVariant(view))));
        const QString titleKey = titleKeyValue.toString();
        QCOMPARE(translate(titleKey), titles.value(view));
        QVERIFY(translate(titleKey) != titleKey);
    }
}

void tst_AppWiring::steamStatusFollowsService() {
    QObject *steam = m_engine->singletonInstance<QObject *>(kAppModule, kSteamType);
    QVERIFY(steam != nullptr);
    QObject *topbar = findObject(m_root, [](QObject *object) {
        return object->metaObject()->indexOfProperty("steamRunning") >= 0;
    });
    QVERIFY(topbar != nullptr);
    const bool available = steam->property("available").toBool();
    QTRY_COMPARE_WITH_TIMEOUT(topbar->property("steamRunning").toBool(), available, kRequestTimeoutMs);
    const QString expected = available ? QString::fromLatin1(kConnectedText) : QString::fromLatin1(kDisconnectedText);
    QTRY_VERIFY(findObject(m_root, [&expected](QObject *object) {
        return object->property("text").toString() == expected;
    }) != nullptr);
}

void tst_AppWiring::eachViewLoadsWhenActive() {
    QVERIFY(m_navigation != nullptr);
    QQuickWindow *window = qobject_cast<QQuickWindow *>(m_root);
    QVERIFY(window != nullptr);
    const QString shotDir = qEnvironmentVariable(kShotDirEnv);
    for (const QString &view : kViews) {
        QMetaObject::invokeMethod(m_navigation, "setView", Q_ARG(QVariant, QVariant(view)));
        QCOMPARE(m_navigation->property("activeView").toString(), view);
        QTRY_VERIFY2(findViewSlot(m_root, view) != nullptr, qPrintable(view));
        QObject *slot = findViewSlot(m_root, view);
        QTRY_VERIFY2(slot->property("item").value<QObject *>() != nullptr, qPrintable(view));
        QVERIFY2(!slot->property("failed").toBool(), qPrintable(view));
        pumpBackend(kViewSettleMs);
        if (!shotDir.isEmpty()) {
            QVERIFY(window->grabWindow().save(QDir(shotDir).filePath(QStringLiteral("app_%1.png").arg(view))));
        }
    }
}

void tst_AppWiring::settingsActionRequestsBackend() {
    QVERIFY(m_navigation != nullptr);
    QMetaObject::invokeMethod(m_navigation, "setView", Q_ARG(QVariant, QVariant(QStringLiteral("settings"))));
    QTRY_VERIFY(findSettingsView(m_root) != nullptr);
    QObject *settings = findSettingsView(m_root);
    QMetaObject::invokeMethod(settings, "actionRequested", Q_ARG(QString, QStringLiteral("autostart")),
                              Q_ARG(QVariant, QVariant(true)));
    const QJsonObject request = waitForRequest(QString::fromLatin1(kToggleMethod));
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QString::fromLatin1(kToggleMethod));
    QCOMPARE(request.value(QStringLiteral("params")).toBool(), true);

    QMetaObject::invokeMethod(settings, "actionRequested", Q_ARG(QString, QStringLiteral("restart")),
                              Q_ARG(QVariant, QVariant()));
    const QJsonObject restartRequest = waitForRequest(QStringLiteral("restart-ui"));
    QCOMPARE(restartRequest.value(QStringLiteral("method")).toString(), QStringLiteral("restart-ui"));
    QVERIFY(restartRequest.value(QStringLiteral("params")).isNull());

    QMetaObject::invokeMethod(settings, "actionRequested", Q_ARG(QString, QStringLiteral("openConfig")),
                              Q_ARG(QVariant, QVariant()));
    const QJsonObject configRequest = waitForRequest(QStringLiteral("open-config-editor"));
    QCOMPARE(configRequest.value(QStringLiteral("method")).toString(), QStringLiteral("open-config-editor"));
    QVERIFY(configRequest.value(QStringLiteral("params")).isNull());
}

void tst_AppWiring::appVersionReachesSettingsView() {
    QVERIFY(m_navigation != nullptr);
    QMetaObject::invokeMethod(m_navigation, "setView", Q_ARG(QVariant, QVariant(QStringLiteral("settings"))));
    QTRY_VERIFY(findSettingsView(m_root) != nullptr);
    QObject *settings = findSettingsView(m_root);
    QCOMPARE(settings->property("appVersion").toString(), QString::fromLatin1(WPE_APP_VERSION));
}

void tst_AppWiring::backendObjectParamsRequest() {
    QQmlComponent probe(m_engine.get());
    probe.setData(QStringLiteral("import QtQuick\n"
                                 "import Wpe.App\n"
                                 "QtObject { Component.onCompleted: Backend.request(\"probe-object\", {a: 1, b: \"x\"}, null) }")
                      .toUtf8(),
                  QUrl(QStringLiteral("qrc:/probe.qml")));
    QVERIFY2(probe.status() == QQmlComponent::Ready, qPrintable(probe.errorString()));
    QObject *created = probe.create();
    QVERIFY(created != nullptr);
    const QJsonObject request = waitForRequest(QStringLiteral("probe-object"));
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("probe-object"));
    QVERIFY(request.value(QStringLiteral("params")).isObject());
    QCOMPARE(request.value(QStringLiteral("params")).toObject().value(QStringLiteral("a")).toInt(), 1);
    QCOMPARE(request.value(QStringLiteral("params")).toObject().value(QStringLiteral("b")).toString(),
             QStringLiteral("x"));
    delete created;
}

void tst_AppWiring::workshopTagsFollowWorkshopFilters() {
    QVERIFY(m_navigation != nullptr);
    QMetaObject::invokeMethod(m_navigation, "setView", Q_ARG(QVariant, QVariant(QStringLiteral("workshop"))));
    QTRY_VERIFY(findViewSlot(m_root, QStringLiteral("workshop")) != nullptr);
    QObject *slot = findViewSlot(m_root, QStringLiteral("workshop"));
    QTRY_VERIFY(slot->property("item").value<QObject *>() != nullptr);
    QObject *workshopView = slot->property("item").value<QObject *>();
    QObject *controller = workshopView->property("controller").value<QObject *>();
    QVERIFY(controller != nullptr);
    QObject *tagsSource = controller->property("tagsSource").value<QObject *>();
    QVERIFY(tagsSource != nullptr);

    QObject *library = m_engine->singletonInstance<QObject *>(kAppModule, kLibraryType);
    QObject *workshopLibrary = m_engine->singletonInstance<QObject *>(kAppModule, kWorkshopLibraryType);
    QVERIFY(library != nullptr);
    QVERIFY(workshopLibrary != nullptr);
    QVERIFY(QMetaObject::invokeMethod(workshopLibrary, "toggleTag", Q_ARG(QString, QStringLiteral("tags")),
                                      Q_ARG(QString, QStringLiteral("Anime"))));
    const QJsonObject saveRequest = waitForRequest(QStringLiteral("save-workshop-filters"));
    QCOMPARE(saveRequest.value(QStringLiteral("method")).toString(), QStringLiteral("save-workshop-filters"));
    QCOMPARE(saveRequest.value(QStringLiteral("params"))
                 .toObject()
                 .value(QStringLiteral("tags"))
                 .toObject()
                 .value(QStringLiteral("Anime"))
                 .toBool(),
             false);
    QVERIFY(library->property("filters").toMap().value(QStringLiteral("tags")).toMap().value(QStringLiteral("Anime")).toBool());

    auto tagsReady = [tagsSource] {
        const QStringList required = tagsSource->property("requiredTags").toStringList();
        const QStringList excluded = tagsSource->property("excludedTags").toStringList();
        return !required.contains(QStringLiteral("Anime")) && required.contains(QStringLiteral("Abstract")) &&
               excluded.contains(QStringLiteral("Mature"));
    };
    QTRY_VERIFY(tagsReady());
}

void tst_AppWiring::livePreviewToggleRequestsBackend() {
    const QString folderId = QString::fromLatin1(kPreviewFolderId);
    QVERIFY(QMetaObject::invokeMethod(m_root, "previewToggleRequested", Q_ARG(QString, folderId)));
    const QJsonObject start = waitForRequest(QStringLiteral("start-preview"));
    QCOMPARE(start.value(QStringLiteral("method")).toString(), QStringLiteral("start-preview"));
    const QJsonObject startParams = start.value(QStringLiteral("params")).toObject();
    QCOMPARE(startParams.value(QStringLiteral("wallpaperId")).toString(), folderId);
    QCOMPARE(startParams.value(QStringLiteral("geometry")).toString(), QString::fromLatin1(kPreviewGeometry));
    QTRY_COMPARE_WITH_TIMEOUT(m_root->property("previewingId").toString(), folderId, kRequestTimeoutMs);

    const QJsonObject running = waitForRequestReply(QStringLiteral("is-preview-running"),
                                                    QJsonObject{{{QStringLiteral("running"), true}}});
    QCOMPARE(running.value(QStringLiteral("method")).toString(), QStringLiteral("is-preview-running"));
    QCOMPARE(m_root->property("previewingId").toString(), folderId);

    QVERIFY(QMetaObject::invokeMethod(m_root, "previewToggleRequested", Q_ARG(QString, folderId)));
    const QJsonObject stop = waitForRequest(QStringLiteral("stop-preview"));
    QCOMPARE(stop.value(QStringLiteral("method")).toString(), QStringLiteral("stop-preview"));
    QTRY_COMPARE_WITH_TIMEOUT(m_root->property("previewingId").toString(), QString(), kRequestTimeoutMs);

    const QJsonObject stopped = waitForRequestReply(QStringLiteral("is-preview-running"),
                                                    QJsonObject{{{QStringLiteral("running"), false}}});
    QCOMPARE(stopped.value(QStringLiteral("method")).toString(), QStringLiteral("is-preview-running"));
    QCOMPARE(m_root->property("previewingId").toString(), QString());
}

void tst_AppWiring::sidebarMountsOnSelection() {
    QVERIFY(m_navigation != nullptr);
    QMetaObject::invokeMethod(m_navigation, "setView", Q_ARG(QVariant, QVariant(QStringLiteral("wallpapers"))));
    QObject *slot = findViewSlot(m_root, QStringLiteral("wallpapers"));
    QVERIFY(slot != nullptr);
    QTRY_VERIFY(slot->property("item").value<QObject *>() != nullptr);
    QObject *homeView = slot->property("item").value<QObject *>();
    pumpBackend(kViewSettleMs);

    homeView->setProperty("selectedFolder", QString());
    m_navigation->setProperty("sidebarHidden", true);

    const QString folderId = QString::fromLatin1(kPreviewFolderId);
    homeView->setProperty("selectedFolder", folderId);

    QObject *shell = findObject(m_root, [](QObject *object) {
        return object->metaObject()->indexOfProperty("hasContent") >= 0;
    });
    QVERIFY(shell != nullptr);
    QTRY_VERIFY(shell->property("hasContent").toBool());
    QTRY_COMPARE_WITH_TIMEOUT(m_navigation->property("sidebarHidden").toBool(), false, kRequestTimeoutMs);
    QTRY_VERIFY_WITH_TIMEOUT(shell->property("width").toDouble() > 300, kRequestTimeoutMs);

    QObject *toolbar = findObject(m_root, [](QObject *object) {
        return object->metaObject()->indexOfSignal("sidebarToggled(bool)") >= 0;
    });
    QVERIFY(toolbar != nullptr);
    QVERIFY(QMetaObject::invokeMethod(toolbar, "sidebarToggled", Q_ARG(bool, false)));
    QTRY_COMPARE_WITH_TIMEOUT(m_navigation->property("sidebarHidden").toBool(), true, kRequestTimeoutMs);
    QTRY_VERIFY_WITH_TIMEOUT(shell->property("width").toDouble() == 0, kRequestTimeoutMs);

    QVERIFY(QMetaObject::invokeMethod(toolbar, "sidebarToggled", Q_ARG(bool, true)));
    QObject *pill = findObject(m_root, [](QObject *object) {
        return object->metaObject()->indexOfProperty("label") >= 0 &&
               object->property("label").toString() == QStringLiteral("Live Preview") &&
               object->metaObject()->indexOfSignal("clicked()") >= 0;
    });
    QVERIFY(pill != nullptr);

    QVERIFY(QMetaObject::invokeMethod(pill, "clicked"));
    const QJsonObject start = waitForRequest(QStringLiteral("start-preview"));
    QCOMPARE(start.value(QStringLiteral("method")).toString(), QStringLiteral("start-preview"));
    const QJsonObject startParams = start.value(QStringLiteral("params")).toObject();
    QCOMPARE(startParams.value(QStringLiteral("wallpaperId")).toString(), folderId);
    QCOMPARE(startParams.value(QStringLiteral("geometry")).toString(), QString::fromLatin1(kPreviewGeometry));

    const QJsonObject running = waitForRequestReply(QStringLiteral("is-preview-running"),
                                                    QJsonObject{{{QStringLiteral("running"), true}}});
    QCOMPARE(running.value(QStringLiteral("method")).toString(), QStringLiteral("is-preview-running"));
    QCOMPARE(m_root->property("previewingId").toString(), folderId);

    QVERIFY(QMetaObject::invokeMethod(pill, "clicked"));
    const QJsonObject stop = waitForRequest(QStringLiteral("stop-preview"));
    QCOMPARE(stop.value(QStringLiteral("method")).toString(), QStringLiteral("stop-preview"));
    QTRY_COMPARE_WITH_TIMEOUT(m_root->property("previewingId").toString(), QString(), kRequestTimeoutMs);

    const QJsonObject stopped = waitForRequestReply(QStringLiteral("is-preview-running"),
                                                    QJsonObject{{{QStringLiteral("running"), false}}});
    QCOMPARE(stopped.value(QStringLiteral("method")).toString(), QStringLiteral("is-preview-running"));
    QCOMPARE(m_root->property("previewingId").toString(), QString());

    homeView->setProperty("selectedFolder", QString());
    m_navigation->setProperty("sidebarHidden", true);
    pumpBackend(kStartupPumpMs);
}

void tst_AppWiring::languageChangeRequestsBackendLanguage() {
    QObject *settings = m_engine->singletonInstance<QObject *>(kAppModule, kSettingsType);
    QVERIFY(settings != nullptr);
    QVERIFY(QMetaObject::invokeMethod(settings, "setValue", Q_ARG(QString, QStringLiteral("language")),
                                      Q_ARG(QVariant, QVariant(QStringLiteral("ru")))));
    const QJsonObject update = waitForRequest(QStringLiteral("update-config"));
    QCOMPARE(update.value(QStringLiteral("params")).toObject().value(QStringLiteral("language")).toString(),
             QStringLiteral("ru"));
    const QJsonObject request = waitForRequest(QStringLiteral("set-language"));
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("set-language"));
    QVERIFY(request.value(QStringLiteral("params")).isString());
    QCOMPARE(request.value(QStringLiteral("params")).toString(), QStringLiteral("ru"));

    QVERIFY(QMetaObject::invokeMethod(settings, "setValue", Q_ARG(QString, QStringLiteral("language")),
                                      Q_ARG(QVariant, QVariant(QStringLiteral("en")))));
    waitForRequest(QStringLiteral("update-config"));
    waitForRequest(QStringLiteral("set-language"));
}

void tst_AppWiring::steamUnsubscribeKillsWallpaperOnBackend() {
    QObject *steam = m_engine->singletonInstance<QObject *>(kAppModule, kSteamType);
    QVERIFY(steam != nullptr);
    int requestId = -1;
    QVERIFY(QMetaObject::invokeMethod(steam, "unsubscribe", Q_RETURN_ARG(int, requestId),
                                      Q_ARG(QString, QStringLiteral("42"))));
    QVERIFY(requestId >= 0);
    const QJsonObject request = waitForRequest(QStringLiteral("kill-wallpaper"));
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("kill-wallpaper"));
    QCOMPARE(request.value(QStringLiteral("params")).toObject().value(QStringLiteral("folderName")).toString(),
             QStringLiteral("42"));
}

void tst_AppWiring::folderChangeReloadsWallpapers() {
    WallpaperFolderWatcher watcher;
    QSignalSpy changedSpy(&watcher, &WallpaperFolderWatcher::changed);
    watcher.setPath(m_workshopDir.path());

    QFile created(QDir(m_workshopDir.path()).filePath(QStringLiteral("new-wallpaper.txt")));
    QVERIFY(created.open(QIODevice::WriteOnly));
    created.write("x");
    created.close();

    QTRY_VERIFY_WITH_TIMEOUT(changedSpy.count() >= 1, kRequestTimeoutMs);
    const QJsonObject request = waitForRequest(QStringLiteral("load-wallpapers"));
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("load-wallpapers"));
}

void tst_AppWiring::homeToSettingsPageTransition() {
    checkPageTransition(QStringLiteral("wallpapers"), QStringLiteral("settings"));
}

void tst_AppWiring::homeToLogsPageTransition() {
    checkPageTransition(QStringLiteral("wallpapers"), QStringLiteral("logs"));
}

void tst_AppWiring::noQmlWarningsAfterAllViews() {
    QCOMPARE(gQmlWarnings, QStringList{});
}

void tst_AppWiring::cleanupTestCase() {
    m_engine.reset();
    m_services.reset();
}

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("wpe-app-tests"));
    QCoreApplication::setApplicationName(QStringLiteral("wpe-app-tests"));
    QCoreApplication::setApplicationVersion(QStringLiteral(WPE_APP_VERSION));
    QTemporaryDir settingsDir;
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, settingsDir.path());
    tst_AppWiring test;
    return QTest::qExec(&test, argc, argv);
}

#include "tst_app_wiring.moc"
