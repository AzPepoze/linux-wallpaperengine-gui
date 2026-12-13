#include "fake_backend.h"
#include "sidebar_properties.h"

#include <QJsonArray>
#include <QSignalSpy>
#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const QString kId = QStringLiteral("local-alpha");

QJsonObject cannedProperties() {
    return QJsonObject{
        {QStringLiteral("speed"),
         QJsonObject{
             {QStringLiteral("type"), QStringLiteral("slider")},
             {QStringLiteral("text"), QStringLiteral("Speed")},
             {QStringLiteral("value"), 1.0},
             {QStringLiteral("min"), 0.0},
             {QStringLiteral("max"), 5.0},
             {QStringLiteral("step"), 0.5},
             {QStringLiteral("order"), 2},
         }},
        {QStringLiteral("enabled"),
         QJsonObject{
             {QStringLiteral("type"), QStringLiteral("bool")},
             {QStringLiteral("text"), QStringLiteral("Enabled")},
             {QStringLiteral("value"), true},
             {QStringLiteral("order"), 1},
         }},
        {QStringLiteral("quality"),
         QJsonObject{
             {QStringLiteral("type"), QStringLiteral("combo")},
             {QStringLiteral("text"), QStringLiteral("Quality")},
             {QStringLiteral("value"), QStringLiteral("high")},
             {QStringLiteral("options"), QJsonArray{QJsonObject{{QStringLiteral("label"), QStringLiteral("High")},
                                                                {QStringLiteral("value"), QStringLiteral("high")}},
                                                    QJsonObject{{QStringLiteral("label"), QStringLiteral("Low")},
                                                                {QStringLiteral("value"), QStringLiteral("low")}}}},
             {QStringLiteral("order"), 0},
         }},
        {QStringLiteral("header"),
         QJsonObject{
             {QStringLiteral("type"), QStringLiteral("group")},
             {QStringLiteral("text"), QStringLiteral("<big>Look</big>")},
             {QStringLiteral("order"), 3},
         }},
    };
}

} // namespace

// ============================
// Helpers
// ============================

namespace {

int rowOf(const WallpaperPropertyModel &model, const QString &name) {
    for (int row = 0; row < model.rowCount(); ++row) {
        if (model.data(model.index(row), WallpaperPropertyModel::NameRole).toString() == name) {
            return row;
        }
    }
    return -1;
}

} // namespace

// ============================
// Tests
// ============================

class TstSidebarProperties : public QObject {
    Q_OBJECT

  private slots:
    void labelPartsSplitHeaders();
    void parsesTypesOptionsAndOrder();
    void loadsSavedValuesAndSendsChanges();
    void resetCallsBackend();
    void batchesLargePropertiesAndCancelsStaleLoad();

  private:
    void loadWithBackend(FakeBackend &backend, WallpaperPropertyModel &model, const QJsonObject &saved);
};

void TstSidebarProperties::labelPartsSplitHeaders() {
    QCOMPARE(labelParts(QStringLiteral("schemecolor"), QStringLiteral("x")).label, QStringLiteral("Theme Color"));

    const LabelParts plain = labelParts(QStringLiteral("speed"), QStringLiteral("Plain text"));
    QCOMPARE(plain.label, QStringLiteral("Plain text"));
    QVERIFY(!plain.pureHeader);
    QVERIFY(plain.header.isEmpty());

    const LabelParts rule = labelParts(QStringLiteral("rule"), QStringLiteral("<hr>"));
    QVERIFY(rule.pureHeader);
    QCOMPARE(rule.header, QStringLiteral("<hr>"));

    const LabelParts big = labelParts(QStringLiteral("title"), QStringLiteral("<big>Title</big> Label"));
    QVERIFY(big.pureHeader);
    QCOMPARE(big.header, QStringLiteral("<big>Title</big> Label"));
}

void TstSidebarProperties::parsesTypesOptionsAndOrder() {
    const QList<PropertyItem> items = parseProperties(cannedProperties());
    QCOMPARE(items.size(), 4);
    QCOMPARE(items.at(0).name, QStringLiteral("quality"));
    QCOMPARE(items.at(0).type, QStringLiteral("combolist"));
    QCOMPARE(items.at(0).options.size(), 2);
    QCOMPARE(items.at(1).name, QStringLiteral("enabled"));
    QCOMPARE(items.at(1).type, QStringLiteral("boolean"));
    QCOMPARE(items.at(1).value, QStringLiteral("1"));
    QCOMPARE(items.at(2).name, QStringLiteral("speed"));
    QCOMPARE(items.at(2).type, QStringLiteral("slider"));
    QCOMPARE(items.at(2).value, QStringLiteral("1"));
    QCOMPARE(items.at(2).max, 5.0);
    QCOMPARE(items.at(2).step, 0.5);
    QCOMPARE(items.at(3).type, QStringLiteral("group"));
    QVERIFY(items.at(3).noteMarkdown.contains(QStringLiteral("Look")));
    QVERIFY(!items.at(3).noteMarkdown.contains(QStringLiteral("<big>")));
}

void TstSidebarProperties::loadWithBackend(FakeBackend &backend, WallpaperPropertyModel &model,
                                           const QJsonObject &saved) {
    model.load(kId);
    const QJsonObject configRequest = backend.nextRequest();
    QCOMPARE(configRequest.value(QStringLiteral("method")).toString(), QStringLiteral("get-config"));
    backend.reply(configRequest, QJsonObject{{QStringLiteral("wallpaperProperties"), QJsonObject{{kId, saved}}}});

    const QJsonObject projectRequest = backend.nextRequest();
    QCOMPARE(projectRequest.value(QStringLiteral("method")).toString(), QStringLiteral("get-wallpaper-project-data"));
    QCOMPARE(projectRequest.value(QStringLiteral("params")).toObject().value(QStringLiteral("id")).toString(), kId);
    backend.reply(projectRequest,
                  QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("properties"), cannedProperties()}});
    QVERIFY(QTest::qWaitFor([&model] { return !model.loading(); }, fake_backend::kWaitMs));
}

void TstSidebarProperties::loadsSavedValuesAndSendsChanges() {
    FakeBackend backend;
    QVERIFY(backend.start());
    WallpaperPropertyModel model(&backend.client());

    loadWithBackend(backend, model, QJsonObject{{QStringLiteral("speed"), QStringLiteral("3")}});
    QCOMPARE(model.count(), 4);
    QVERIFY(model.hasSavedValues());
    const int speed = rowOf(model, QStringLiteral("speed"));
    QCOMPARE(model.data(model.index(speed), WallpaperPropertyModel::ValueRole).toString(), QStringLiteral("3"));
    QCOMPARE(model.data(model.index(speed), WallpaperPropertyModel::HasSavedRole).toBool(), true);

    model.setValue(QStringLiteral("speed"), QStringLiteral("4"));
    QCOMPARE(model.data(model.index(speed), WallpaperPropertyModel::ValueRole).toString(), QStringLiteral("4"));
    const QJsonObject save = backend.nextRequest();
    QCOMPARE(save.value(QStringLiteral("method")).toString(), QStringLiteral("save-wallpaper-property"));
    const QJsonObject params = save.value(QStringLiteral("params")).toObject();
    QCOMPARE(params.value(QStringLiteral("id")).toString(), kId);
    QCOMPARE(params.value(QStringLiteral("key")).toString(), QStringLiteral("speed"));
    QCOMPARE(params.value(QStringLiteral("value")).toString(), QStringLiteral("4"));
}

void TstSidebarProperties::resetCallsBackend() {
    FakeBackend backend;
    QVERIFY(backend.start());
    WallpaperPropertyModel model(&backend.client());
    loadWithBackend(backend, model, QJsonObject{{QStringLiteral("speed"), QStringLiteral("3")}});

    model.resetValue(QStringLiteral("speed"));
    const int speed = rowOf(model, QStringLiteral("speed"));
    QCOMPARE(model.data(model.index(speed), WallpaperPropertyModel::HasSavedRole).toBool(), false);
    QCOMPARE(model.data(model.index(speed), WallpaperPropertyModel::ValueRole).toString(), QStringLiteral("1"));
    const QJsonObject reset = backend.nextRequest();
    QCOMPARE(reset.value(QStringLiteral("method")).toString(), QStringLiteral("reset-wallpaper-property"));
    QCOMPARE(reset.value(QStringLiteral("params")).toObject().value(QStringLiteral("key")).toString(),
             QStringLiteral("speed"));

    model.setValue(QStringLiteral("speed"), QStringLiteral("2"));
    backend.nextRequest();
    model.resetAll();
    QVERIFY(!model.hasSavedValues());
    const QJsonObject resetAll = backend.nextRequest();
    QCOMPARE(resetAll.value(QStringLiteral("method")).toString(), QStringLiteral("reset-wallpaper-properties"));
    QCOMPARE(resetAll.value(QStringLiteral("params")).toObject().value(QStringLiteral("id")).toString(), kId);
}

void TstSidebarProperties::batchesLargePropertiesAndCancelsStaleLoad() {
    FakeBackend backend;
    QVERIFY(backend.start());
    WallpaperPropertyModel model(&backend.client());

    loadWithBackend(backend, model, QJsonObject{});
    QCOMPARE(model.count(), 4);

    // Loading a new wallpaper clears old rows immediately.
    model.load(QStringLiteral("local-beta"));
    QCOMPARE(model.count(), 0);
    QVERIFY(model.loading());

    const QJsonObject betaConfig = backend.nextRequest();
    const QJsonObject betaProject = backend.nextRequest();

    // Switching again before beta finishes cancels beta and only applies gamma.
    model.load(QStringLiteral("local-gamma"));
    const QJsonObject gammaConfig = backend.nextRequest();
    const QJsonObject gammaProject = backend.nextRequest();

    backend.reply(betaConfig, QJsonObject{{QStringLiteral("wallpaperProperties"), QJsonObject{}}});
    backend.reply(betaProject,
                  QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("properties"), cannedProperties()}});

    QJsonObject manyProperties;
    for (int i = 0; i < 20; ++i) {
        manyProperties.insert(QStringLiteral("prop_%1").arg(i, 2, 10, QLatin1Char('0')),
                              QJsonObject{
                                  {QStringLiteral("type"), QStringLiteral("bool")},
                                  {QStringLiteral("text"), QStringLiteral("Option %1").arg(i)},
                                  {QStringLiteral("value"), false},
                                  {QStringLiteral("order"), i},
                              });
    }
    backend.reply(gammaConfig, QJsonObject{{QStringLiteral("wallpaperProperties"), QJsonObject{}}});
    backend.reply(gammaProject,
                  QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("properties"), manyProperties}});

    QVERIFY(QTest::qWaitFor([&model] { return !model.loading(); }, fake_backend::kWaitMs));
    QCOMPARE(model.wallpaperId(), QStringLiteral("local-gamma"));
    QCOMPARE(model.count(), 20);
}

LWPE_GUI_REGISTER_TEST(TstSidebarProperties)
#include "tst_sidebar_properties.moc"
