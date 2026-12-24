#include "settings_store.h"

#include "backend_client.h"
#include "log_categories.h"

#include <QHash>
#include <QJSValue>
#include <QJsonObject>
#include <QPointer>

// ============================
// Config
// ============================

namespace {

const QString kGetConfig = QStringLiteral("get-config");
const QString kUpdateConfig = QStringLiteral("update-config");
const QString kSetLanguage = QStringLiteral("set-language");
const QString kSuccessKey = QStringLiteral("success");
const QString kEnableScrollMask = QStringLiteral("enableScrollMask");
const QString kEnableGridWarpAnimation = QStringLiteral("enableGridWarpAnimation");
const QString kPerformanceMode = QStringLiteral("performanceMode");
const QString kTransparentUi = QStringLiteral("transparentUi");
const QString kUiTransparency = QStringLiteral("uiTransparency");
const QString kDynamicUiTheme = QStringLiteral("dynamicUiTheme");
const QString kDynamicSidebarTheme = QStringLiteral("dynamicSidebarTheme");
const QString kLanguage = QStringLiteral("language");
const QString kDoubleClickApply = QStringLiteral("doubleClickApply");
const QString kScrollSpeed = QStringLiteral("scrollSpeed");

constexpr int kDefaultUiTransparency = 90;
constexpr double kDefaultScrollSpeed = 1.0;
constexpr char kDefaultLanguage[] = "en";

} // namespace

// ============================
// Types
// ============================

namespace {

using Notifier = void (SettingsStore::*)();

}

// ============================
// State
// ============================

namespace {

const QHash<QString, Notifier> kNotifiers{
    {kEnableScrollMask, &SettingsStore::enableScrollMaskChanged},
    {kEnableGridWarpAnimation, &SettingsStore::enableGridWarpAnimationChanged},
    {kPerformanceMode, &SettingsStore::performanceModeChanged},
    {kTransparentUi, &SettingsStore::transparentUiChanged},
    {kUiTransparency, &SettingsStore::uiTransparencyChanged},
    {kDynamicUiTheme, &SettingsStore::dynamicUiThemeChanged},
    {kDynamicSidebarTheme, &SettingsStore::dynamicSidebarThemeChanged},
    {kLanguage, &SettingsStore::languageChanged},
    {kDoubleClickApply, &SettingsStore::doubleClickApplyChanged},
    {kScrollSpeed, &SettingsStore::scrollSpeedChanged},
};

}

// ============================
// Helpers
// ============================

namespace {

QVariantMap defaultValues() {
    return {
        {kEnableScrollMask, true},
        {kEnableGridWarpAnimation, true},
        {kPerformanceMode, false},
        {kTransparentUi, true},
        {kUiTransparency, kDefaultUiTransparency},
        {kDynamicUiTheme, true},
        {kDynamicSidebarTheme, true},
        {kLanguage, QString::fromLatin1(kDefaultLanguage)},
        {kDoubleClickApply, false},
        {kScrollSpeed, kDefaultScrollSpeed},
    };
}

QVariant plainValue(const QVariant &value) {
    if (value.typeId() == qMetaTypeId<QJSValue>()) {
        return value.value<QJSValue>().toVariant();
    }
    return value;
}

} // namespace

// ============================
// Main logic
// ============================

SettingsStore::SettingsStore(BackendClient *client, QObject *parent)
    : QObject(parent), m_client(client), m_values(defaultValues()) {}

void SettingsStore::load() {
    QPointer<SettingsStore> self(this);
    m_client->call(kGetConfig, {}, [self](QJsonValue result, QString error) {
        if (!self) {
            return;
        }
        if (!error.isEmpty()) {
            qCWarning(lcSettings) << "Cannot load config:" << error;
            return;
        }
        self->applyConfig(result.toObject());
    });
}

QVariant SettingsStore::value(const QString &key) const {
    return m_values.value(key);
}

void SettingsStore::setValue(const QString &key, const QVariant &value) {
    const QVariant plain = plainValue(value);
    storeLocal(key, plain);
    sendUpdate(key, plain);
    if (key == kLanguage) {
        sendLanguage(plain.toString());
    }
}

void SettingsStore::preview(const QString &key, const QVariant &value) {
    storeLocal(key, plainValue(value));
}

void SettingsStore::applyConfig(const QJsonObject &config) {
    m_values = defaultValues();
    for (auto it = config.constBegin(); it != config.constEnd(); ++it) {
        if (it.key() != kSuccessKey) {
            m_values.insert(it.key(), it.value().toVariant());
        }
    }
    for (auto it = kNotifiers.constBegin(); it != kNotifiers.constEnd(); ++it) {
        (this->*it.value())();
    }
    emit loaded();
}

void SettingsStore::storeLocal(const QString &key, const QVariant &value) {
    m_values.insert(key, value);
    emit valueChanged(key, value);
    const Notifier notifier = kNotifiers.value(key);
    if (notifier) {
        (this->*notifier)();
    }
}

void SettingsStore::sendUpdate(const QString &key, const QVariant &value) {
    const QJsonObject params{{key, QJsonValue::fromVariant(value)}};
    QPointer<SettingsStore> self(this);
    m_client->call(kUpdateConfig, params, [self, key](QJsonValue result, QString error) {
        const bool succeeded = result.toObject().value(kSuccessKey).toBool(true);
        if (error.isEmpty() && succeeded) {
            if (self) {
                emit self->valueSaved(key);
            }
            return;
        }
        const QString reason = error.isEmpty() ? QStringLiteral("rejected") : error;
        qCWarning(lcSettings) << "Cannot save setting" << key << ":" << reason;
        if (self) {
            emit self->saveFailed(key, reason);
        }
    });
}

// Only setValue reaches here, so config loads never echo set-language back.
void SettingsStore::sendLanguage(const QString &code) {
    if (code.isEmpty()) {
        return;
    }
    m_client->request(kSetLanguage, QJSValue(code), QJSValue());
}
