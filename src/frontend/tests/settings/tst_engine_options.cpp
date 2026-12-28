#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const char *kSettingsUrl = "qrc:/qt/qml/LwpeGui/Features/Settings/EngineOptionSettings.qml";

const char *kProbeQml = R"(
import QtQml
import "qrc:/qt/qml/LwpeGui/Features/Settings/EngineOptions.js" as EngineOptions

QtObject {
    property var groups: []
    property var settingGroups: []

    function rowNames(page) {
        return EngineOptions.pageRows(groups, settingGroups, page).map(row => row.longName)
    }

    function titleOf(name) {
        return EngineOptions.titleFor(EngineOptions.findOption(groups, name))
    }

    function choices(name) {
        const known = EngineOptions.knownEntry(name)
        return EngineOptions.choicesFor(EngineOptions.findOption(groups, name), known, key => key)
    }
}
)";

const char *kFakeSettingsQml = R"(
import QtQml

QtObject {
    property var stored: ({})

    function value(key) {
        return stored[key]
    }

    function set(key, next) {
        stored = Object.assign({}, stored, ({ [key]: next }))
    }

    function setTyped(key, next) {
        set(key, next)
    }
}
)";

const char *kOptionsJson = R"([
  { "id": "graphics", "title": "Graphics", "options": [
    { "names": ["--example-option"], "kind": "flag", "default": "", "description": "Unknown flag", "setting": true, "live": false },
    { "names": ["-f", "--fps"], "kind": "int", "default": "0", "description": "Fps", "setting": true, "live": true },
    { "names": ["--scaling"], "kind": "enum", "default": "", "choices": ["default", "stretch", "fit", "fill"], "description": "Scale", "setting": true, "live": true },
    { "names": ["--video-ram"], "kind": "flag", "default": "", "description": "Video", "setting": true, "live": false },
    { "names": ["--antialias"], "kind": "enum", "default": "off", "choices": ["off", "fxaa"], "description": "AA", "setting": true, "live": false },
    { "names": ["--layer"], "kind": "enum", "default": "bottom", "choices": ["bottom", "top"], "description": "Layer", "setting": true, "live": false },
    { "names": ["--transition-mode"], "kind": "enum", "default": "", "choices": ["freeze", "continue"], "description": "Mode", "setting": true, "live": false }
  ] },
  { "id": "audio", "title": "Audio", "options": [
    { "names": ["--silent"], "kind": "flag", "default": "", "description": "Silent", "setting": true, "live": false }
  ] },
  { "id": "hidden", "title": "Hidden", "options": [
    { "names": ["--not-a-setting"], "kind": "flag", "default": "", "description": "Hidden", "setting": false, "live": false }
  ] }
])";

const char *kSettingsJson = R"([
  { "section": "general", "heading": "Picture", "options": ["--fps", "--scaling", "--layer"] },
  { "section": "general", "heading": "Quality", "options": ["--antialias"] },
  { "section": "general", "heading": "Transition", "options": ["--transition-mode"] },
  { "section": "audio", "heading": "", "options": ["--silent"] },
  { "section": "advanced", "heading": "System", "options": ["--video-ram"] }
])";

const char *kTransitionFreezeJson = R"([
  { "id": "graphics", "title": "Graphics", "options": [
    { "names": ["--transition-mode"], "kind": "enum", "default": "freeze", "choices": ["freeze", "continue"], "description": "Mode", "setting": true, "live": false }
  ] }
])";

QVariantList parseGroups(const char *json) {
    return QJsonDocument::fromJson(QByteArray(json)).array().toVariantList();
}

QObject *createFrom(QQmlEngine &engine, const QString &qml) {
    QQmlComponent component(&engine);
    component.setData(qml.toUtf8(), QUrl());
    return component.create();
}

QVariant invokeValue(QObject *target, const char *method, const QVariant &arg) {
    QVariant result;
    QMetaObject::invokeMethod(target, method, Q_RETURN_ARG(QVariant, result), Q_ARG(QVariant, arg));
    return result;
}

QVariant invokeTwo(QObject *target, const char *method, const QVariant &first, const QVariant &second) {
    QVariant result;
    QMetaObject::invokeMethod(target, method, Q_RETURN_ARG(QVariant, result), Q_ARG(QVariant, first),
                              Q_ARG(QVariant, second));
    return result;
}

QVariantMap optionsOf(QObject *fake) {
    return fake->property("stored").toMap().value(QStringLiteral("engineOptions")).toMap();
}

QStringList namesOf(const QVariant &list) {
    QStringList names;
    for (const QVariant &item : list.toList()) {
        names << item.toString();
    }
    return names;
}

} // namespace

// ============================
// Tests
// ============================

class TstEngineOptions : public QObject {
    Q_OBJECT

  private:
    QQmlEngine engine;

  private slots:
    void showsRowsInSettingsOrder();
    void showsUnknownOptionsAfterKnownWithTitle();
    void scalingDefaultChoiceIsNotAddedTwice();
    void transitionModeAddsDefaultEntryOnlyForEmptyDefault();
    void unsetWritesNull();
    void numberIsStoredAsNumber();
    void invalidNumberIsNotStored();
    void quickEditsOfDifferentOptionsSurvive();
    void readsAndWritesUnderAnotherSpelling();
};

void TstEngineOptions::showsRowsInSettingsOrder() {
    QScopedPointer<QObject> probe(createFrom(engine, QString::fromUtf8(kProbeQml)));
    QVERIFY(!probe.isNull());
    probe->setProperty("groups", parseGroups(kOptionsJson));
    probe->setProperty("settingGroups", parseGroups(kSettingsJson));
    QCOMPARE(namesOf(invokeValue(probe.data(), "rowNames", QVariant(QStringLiteral("engine")))),
             QStringList({QStringLiteral("--fps"), QStringLiteral("--scaling"), QStringLiteral("--layer"),
                          QStringLiteral("--antialias"), QStringLiteral("--transition-mode")}));
    QCOMPARE(namesOf(invokeValue(probe.data(), "rowNames", QVariant(QStringLiteral("audio")))),
             QStringList({QStringLiteral("--silent")}));
    QCOMPARE(namesOf(invokeValue(probe.data(), "rowNames", QVariant(QStringLiteral("engineAdvanced")))),
             QStringList({QStringLiteral("--video-ram"), QStringLiteral("--example-option")}));
}

void TstEngineOptions::showsUnknownOptionsAfterKnownWithTitle() {
    QScopedPointer<QObject> probe(createFrom(engine, QString::fromUtf8(kProbeQml)));
    QVERIFY(!probe.isNull());
    probe->setProperty("groups", parseGroups(kOptionsJson));
    QCOMPARE(invokeValue(probe.data(), "titleOf", QVariant(QStringLiteral("--video-ram"))).toString(),
             QStringLiteral("Video RAM"));
    QCOMPARE(invokeValue(probe.data(), "titleOf", QVariant(QStringLiteral("--example-option"))).toString(),
             QStringLiteral("Example Option"));
}

void TstEngineOptions::scalingDefaultChoiceIsNotAddedTwice() {
    QScopedPointer<QObject> probe(createFrom(engine, QString::fromUtf8(kProbeQml)));
    QVERIFY(!probe.isNull());
    probe->setProperty("groups", parseGroups(kOptionsJson));
    const QVariantList choices = invokeValue(probe.data(), "choices", QVariant(QStringLiteral("--scaling"))).toList();
    QStringList values;
    for (const QVariant &choice : choices) {
        values << choice.toMap().value(QStringLiteral("value")).toString();
    }
    QCOMPARE(values, QStringList({QStringLiteral("default"), QStringLiteral("stretch"), QStringLiteral("fit"),
                                  QStringLiteral("fill")}));
}

void TstEngineOptions::transitionModeAddsDefaultEntryOnlyForEmptyDefault() {
    QScopedPointer<QObject> probe(createFrom(engine, QString::fromUtf8(kProbeQml)));
    QVERIFY(!probe.isNull());
    probe->setProperty("groups", parseGroups(kOptionsJson));
    const QVariantList emptyDefault =
        invokeValue(probe.data(), "choices", QVariant(QStringLiteral("--transition-mode"))).toList();
    QCOMPARE(emptyDefault.size(), 3);
    QCOMPARE(emptyDefault.first().toMap().value(QStringLiteral("value")).toString(), QString());

    probe->setProperty("groups", parseGroups(kTransitionFreezeJson));
    const QVariantList freezeDefault =
        invokeValue(probe.data(), "choices", QVariant(QStringLiteral("--transition-mode"))).toList();
    QCOMPARE(freezeDefault.size(), 2);
    QCOMPARE(freezeDefault.first().toMap().value(QStringLiteral("value")).toString(), QStringLiteral("freeze"));
}

void TstEngineOptions::unsetWritesNull() {
    QScopedPointer<QObject> fake(createFrom(engine, QString::fromUtf8(kFakeSettingsQml)));
    QVERIFY(!fake.isNull());
    QQmlComponent adapterComponent(&engine, QUrl(QString::fromUtf8(kSettingsUrl)));
    QScopedPointer<QObject> adapter(adapterComponent.createWithInitialProperties(
        {{QStringLiteral("base"), QVariant::fromValue(fake.data())},
         {QStringLiteral("groups"), parseGroups(kOptionsJson)}}));
    QVERIFY(!adapter.isNull());
    invokeTwo(adapter.data(), "set", QVariant(QStringLiteral("--fps")), QVariant());
    const QVariantMap stored = optionsOf(fake.data());
    QVERIFY(stored.contains(QStringLiteral("--fps")));
    QVERIFY(stored.value(QStringLiteral("--fps")).isNull());
}

void TstEngineOptions::numberIsStoredAsNumber() {
    QScopedPointer<QObject> fake(createFrom(engine, QString::fromUtf8(kFakeSettingsQml)));
    QVERIFY(!fake.isNull());
    QQmlComponent adapterComponent(&engine, QUrl(QString::fromUtf8(kSettingsUrl)));
    QScopedPointer<QObject> adapter(adapterComponent.createWithInitialProperties(
        {{QStringLiteral("base"), QVariant::fromValue(fake.data())},
         {QStringLiteral("groups"), parseGroups(kOptionsJson)}}));
    QVERIFY(!adapter.isNull());
    invokeTwo(adapter.data(), "setTyped", QVariant(QStringLiteral("--fps")), QVariant(30.0));
    const QVariant stored = optionsOf(fake.data()).value(QStringLiteral("--fps"));
    QCOMPARE(stored.typeId(), QMetaType::Double);
    QCOMPARE(stored.toDouble(), 30.0);
}

void TstEngineOptions::invalidNumberIsNotStored() {
    QScopedPointer<QObject> fake(createFrom(engine, QString::fromUtf8(kFakeSettingsQml)));
    QVERIFY(!fake.isNull());
    QQmlComponent adapterComponent(&engine, QUrl(QString::fromUtf8(kSettingsUrl)));
    QScopedPointer<QObject> adapter(adapterComponent.createWithInitialProperties(
        {{QStringLiteral("base"), QVariant::fromValue(fake.data())},
         {QStringLiteral("groups"), parseGroups(kOptionsJson)}}));
    QVERIFY(!adapter.isNull());
    invokeTwo(adapter.data(), "setTyped", QVariant(QStringLiteral("--fps")), QVariant(QStringLiteral("abc")));
    QVERIFY(!optionsOf(fake.data()).contains(QStringLiteral("--fps")));
}

void TstEngineOptions::quickEditsOfDifferentOptionsSurvive() {
    QScopedPointer<QObject> fake(createFrom(engine, QString::fromUtf8(kFakeSettingsQml)));
    QVERIFY(!fake.isNull());
    QQmlComponent adapterComponent(&engine, QUrl(QString::fromUtf8(kSettingsUrl)));
    QScopedPointer<QObject> adapter(adapterComponent.createWithInitialProperties(
        {{QStringLiteral("base"), QVariant::fromValue(fake.data())},
         {QStringLiteral("groups"), parseGroups(kOptionsJson)}}));
    QVERIFY(!adapter.isNull());
    invokeTwo(adapter.data(), "setTyped", QVariant(QStringLiteral("--fps")), QVariant(30.0));
    invokeTwo(adapter.data(), "set", QVariant(QStringLiteral("--antialias")), QVariant(QStringLiteral("fxaa")));
    const QVariantMap stored = optionsOf(fake.data());
    QCOMPARE(stored.value(QStringLiteral("--fps")).toDouble(), 30.0);
    QCOMPARE(stored.value(QStringLiteral("--antialias")).toString(), QStringLiteral("fxaa"));
}

void TstEngineOptions::readsAndWritesUnderAnotherSpelling() {
    QScopedPointer<QObject> fake(createFrom(engine, QString::fromUtf8(kFakeSettingsQml)));
    QVERIFY(!fake.isNull());
    QQmlComponent adapterComponent(&engine, QUrl(QString::fromUtf8(kSettingsUrl)));
    QScopedPointer<QObject> adapter(adapterComponent.createWithInitialProperties(
        {{QStringLiteral("base"), QVariant::fromValue(fake.data())},
         {QStringLiteral("groups"), parseGroups(kOptionsJson)}}));
    QVERIFY(!adapter.isNull());
    fake->setProperty("stored", QVariantMap{{QStringLiteral("engineOptions"), QVariantMap{{QStringLiteral("-f"), 24.0}}}});
    QCOMPARE(invokeValue(adapter.data(), "value", QVariant(QStringLiteral("--fps"))).toDouble(), 24.0);
    invokeTwo(adapter.data(), "setTyped", QVariant(QStringLiteral("-f")), QVariant(12.0));
    const QVariantMap stored = optionsOf(fake.data());
    QVERIFY(stored.value(QStringLiteral("-f")).isNull());
    QCOMPARE(stored.value(QStringLiteral("--fps")).toDouble(), 12.0);
    QCOMPARE(invokeValue(adapter.data(), "value", QVariant(QStringLiteral("-f"))).toDouble(), 12.0);
}

LWPE_GUI_REGISTER_TEST(TstEngineOptions)
#include "tst_engine_options.moc"
