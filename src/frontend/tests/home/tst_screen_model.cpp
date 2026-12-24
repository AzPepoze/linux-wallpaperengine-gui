#include "fake_backend.h"
#include "screen_model.h"

#include <QJsonArray>
#include <QSignalSpy>
#include "../test_main.h"

// ============================
// Helpers
// ============================

namespace {

const QJsonObject kTwoScreensConfig{
    {QStringLiteral("cloneMode"), false},
    {QStringLiteral("spanMode"), false},
    {QStringLiteral("screens"), QJsonArray{QJsonObject{{QStringLiteral("name"), QStringLiteral("DP-1")},
                                                       {QStringLiteral("wallpaper"), QStringLiteral("111")}}}},
};

void loadTwoScreens(FakeBackend &backend, ScreenModel &model) {
    model.refresh();
    const QJsonObject screens = backend.nextRequest();
    backend.reply(screens, QJsonObject{{QStringLiteral("screens"),
                                        QJsonArray{QStringLiteral("DP-1"), QStringLiteral("HDMI-1")}}});
    const QJsonObject config = backend.nextRequest();
    backend.reply(config, kTwoScreensConfig);
}

} // namespace

// ============================
// Tests
// ============================

class TstScreenModel : public QObject {
    Q_OBJECT

  private slots:
    void refreshMergesScreensAndAssignments();
    void screensChangedEventRefreshes();
    void applyToSelectedScreenSendsSetWallpaper();
    void applyInCloneModeSetsEveryScreen();
    void appliedWaitsForBackendReply();
    void applyFailedCarriesBackendError();
    void spanNeedsTwoScreens();
    void toggleCloneSendsGlobalWallpaperOnlyWhenGiven();
};

void TstScreenModel::refreshMergesScreensAndAssignments() {
    FakeBackend backend;
    QVERIFY(backend.start());
    ScreenModel model(&backend.client());
    loadTwoScreens(backend, model);

    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, fake_backend::kWaitMs));
    QCOMPARE(model.data(model.index(0), ScreenModel::NameRole).toString(), QStringLiteral("DP-1"));
    QCOMPARE(model.data(model.index(0), ScreenModel::WallpaperRole).toString(), QStringLiteral("111"));
    QCOMPARE(model.data(model.index(1), ScreenModel::WallpaperRole).toString(), QString());
    QCOMPARE(model.selectedScreen(), QStringLiteral("DP-1"));
}

void TstScreenModel::screensChangedEventRefreshes() {
    FakeBackend backend;
    QVERIFY(backend.start());
    ScreenModel model(&backend.client());

    backend.sendEvent(QStringLiteral("screens-changed"), QJsonValue());
    const QJsonObject request = backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("get-screens"));
}

void TstScreenModel::applyToSelectedScreenSendsSetWallpaper() {
    FakeBackend backend;
    QVERIFY(backend.start());
    ScreenModel model(&backend.client());
    loadTwoScreens(backend, model);
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, fake_backend::kWaitMs));

    QSignalSpy applied(&model, &ScreenModel::applied);
    model.apply(QStringLiteral("333"));
    const QJsonObject request = backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("set-wallpaper"));
    const QJsonObject params = request.value(QStringLiteral("params")).toObject();
    QCOMPARE(params.value(QStringLiteral("id")).toString(), QStringLiteral("333"));
    QCOMPARE(params.value(QStringLiteral("screen")).toString(), QStringLiteral("DP-1"));
    backend.reply(request, QJsonObject{{QStringLiteral("success"), true}});

    QVERIFY(QTest::qWaitFor(
        [&] { return model.data(model.index(0), ScreenModel::WallpaperRole).toString() == QLatin1String("333"); },
        fake_backend::kWaitMs));
    QCOMPARE(applied.count(), 1);
}

void TstScreenModel::applyInCloneModeSetsEveryScreen() {
    FakeBackend backend;
    QVERIFY(backend.start());
    ScreenModel model(&backend.client());

    model.refresh();
    backend.reply(backend.nextRequest(), QJsonObject{{QStringLiteral("screens"),
                                                      QJsonArray{QStringLiteral("DP-1"), QStringLiteral("HDMI-1")}}});
    backend.reply(backend.nextRequest(), QJsonObject{{QStringLiteral("cloneMode"), true}});
    QVERIFY(QTest::qWaitFor([&] { return model.cloneMode(); }, fake_backend::kWaitMs));

    QSignalSpy applied(&model, &ScreenModel::applied);
    model.apply(QStringLiteral("222"));
    QStringList screens;
    for (int i = 0; i < 2; ++i) {
        const QJsonObject request = backend.nextRequest();
        QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("set-wallpaper"));
        const QJsonObject params = request.value(QStringLiteral("params")).toObject();
        QCOMPARE(params.value(QStringLiteral("id")).toString(), QStringLiteral("222"));
        screens.append(params.value(QStringLiteral("screen")).toString());
        backend.reply(request, QJsonObject{{QStringLiteral("success"), true}});
    }
    QCOMPARE(screens, (QStringList{QStringLiteral("DP-1"), QStringLiteral("HDMI-1")}));
    QVERIFY(QTest::qWaitFor([&] { return applied.count() == 1; }, fake_backend::kWaitMs));
    QCOMPARE(applied.at(0).at(1).toString(), QStringLiteral("all displays"));
}

void TstScreenModel::appliedWaitsForBackendReply() {
    FakeBackend backend;
    QVERIFY(backend.start());
    ScreenModel model(&backend.client());
    loadTwoScreens(backend, model);
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, fake_backend::kWaitMs));

    QSignalSpy applied(&model, &ScreenModel::applied);
    QSignalSpy applyFailed(&model, &ScreenModel::applyFailed);
    model.apply(QStringLiteral("444"));
    const QJsonObject request = backend.nextRequest();
    QCOMPARE(applied.count(), 0);
    QCOMPARE(applyFailed.count(), 0);
    backend.reply(request, QJsonObject{{QStringLiteral("success"), true}});
    QVERIFY(QTest::qWaitFor([&] { return applied.count() == 1; }, fake_backend::kWaitMs));
    QCOMPARE(applied.at(0).at(0).toString(), QStringLiteral("444"));
    QCOMPARE(applied.at(0).at(1).toString(), QStringLiteral("DP-1"));
    QCOMPARE(applyFailed.count(), 0);
}

void TstScreenModel::applyFailedCarriesBackendError() {
    FakeBackend backend;
    QVERIFY(backend.start());
    ScreenModel model(&backend.client());
    loadTwoScreens(backend, model);
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 2; }, fake_backend::kWaitMs));

    QSignalSpy applied(&model, &ScreenModel::applied);
    QSignalSpy applyFailed(&model, &ScreenModel::applyFailed);
    model.apply(QStringLiteral("555"));
    backend.replyError(backend.nextRequest(), QStringLiteral("boom"));
    QVERIFY(QTest::qWaitFor([&] { return applyFailed.count() == 1; }, fake_backend::kWaitMs));
    QCOMPARE(applyFailed.at(0).at(0).toString(), QStringLiteral("555"));
    QCOMPARE(applyFailed.at(0).at(1).toString(), QStringLiteral("DP-1"));
    QCOMPARE(applyFailed.at(0).at(2).toString(), QStringLiteral("boom"));
    QCOMPARE(applied.count(), 0);
}

void TstScreenModel::spanNeedsTwoScreens() {
    FakeBackend backend;
    QVERIFY(backend.start());
    ScreenModel model(&backend.client());
    model.refresh();
    backend.reply(backend.nextRequest(), QJsonObject{{QStringLiteral("screens"), QJsonArray{QStringLiteral("DP-1")}}});
    backend.reply(backend.nextRequest(), QJsonObject{});
    QVERIFY(QTest::qWaitFor([&] { return model.count() == 1; }, fake_backend::kWaitMs));

    QSignalSpy errors(&model, &ScreenModel::errorOccurred);
    model.toggleSpanMode(true);
    QCOMPARE(errors.count(), 1);
    QVERIFY(!backend.hasRequest(200));
}

void TstScreenModel::toggleCloneSendsGlobalWallpaperOnlyWhenGiven() {
    FakeBackend backend;
    QVERIFY(backend.start());
    ScreenModel model(&backend.client());

    model.toggleCloneMode(true, QVariant(QStringLiteral("444")));
    const QJsonObject withGlobal = backend.nextRequest().value(QStringLiteral("params")).toObject();
    QCOMPARE(withGlobal.value(QStringLiteral("enabled")).toBool(), true);
    QCOMPARE(withGlobal.value(QStringLiteral("globalWallpaper")).toString(), QStringLiteral("444"));

    model.toggleCloneMode(false);
    const QJsonObject withoutGlobal = backend.nextRequest().value(QStringLiteral("params")).toObject();
    QCOMPARE(withoutGlobal.value(QStringLiteral("enabled")).toBool(), false);
    QVERIFY(!withoutGlobal.contains(QStringLiteral("globalWallpaper")));
}

LWPE_GUI_REGISTER_TEST(TstScreenModel)
#include "tst_screen_model.moc"
