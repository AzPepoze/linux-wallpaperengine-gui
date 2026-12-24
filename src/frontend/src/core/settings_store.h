#pragma once

#include <QObject>
#include <QString>
#include <QVariant>
#include <QVariantMap>

class BackendClient;

// Keep in step with scrollSpeedRange in qml/Features/Settings/SettingsSchema.js.
inline constexpr double kScrollSpeedMin = 0.5;
inline constexpr double kScrollSpeedMax = 2.0;

class SettingsStore : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool enableScrollMask READ enableScrollMask WRITE setEnableScrollMask NOTIFY enableScrollMaskChanged)
    Q_PROPERTY(bool enableGridWarpAnimation READ enableGridWarpAnimation WRITE setEnableGridWarpAnimation NOTIFY
                   enableGridWarpAnimationChanged)
    Q_PROPERTY(bool performanceMode READ performanceMode WRITE setPerformanceMode NOTIFY performanceModeChanged)
    Q_PROPERTY(bool transparentUi READ transparentUi WRITE setTransparentUi NOTIFY transparentUiChanged)
    Q_PROPERTY(int uiTransparency READ uiTransparency WRITE setUiTransparency NOTIFY uiTransparencyChanged)
    Q_PROPERTY(bool dynamicUiTheme READ dynamicUiTheme WRITE setDynamicUiTheme NOTIFY dynamicUiThemeChanged)
    Q_PROPERTY(bool dynamicSidebarTheme READ dynamicSidebarTheme WRITE setDynamicSidebarTheme NOTIFY
                   dynamicSidebarThemeChanged)
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    Q_PROPERTY(bool doubleClickApply READ doubleClickApply WRITE setDoubleClickApply NOTIFY doubleClickApplyChanged)
    Q_PROPERTY(double scrollSpeed READ scrollSpeed WRITE setScrollSpeed NOTIFY scrollSpeedChanged)

  public:
    explicit SettingsStore(BackendClient *client, QObject *parent = nullptr);

    bool enableScrollMask() const { return value(QStringLiteral("enableScrollMask")).toBool(); }
    bool enableGridWarpAnimation() const { return value(QStringLiteral("enableGridWarpAnimation")).toBool(); }
    bool performanceMode() const { return value(QStringLiteral("performanceMode")).toBool(); }
    bool transparentUi() const { return value(QStringLiteral("transparentUi")).toBool(); }
    int uiTransparency() const { return value(QStringLiteral("uiTransparency")).toInt(); }
    bool dynamicUiTheme() const { return value(QStringLiteral("dynamicUiTheme")).toBool(); }
    bool dynamicSidebarTheme() const { return value(QStringLiteral("dynamicSidebarTheme")).toBool(); }
    QString language() const { return value(QStringLiteral("language")).toString(); }
    bool doubleClickApply() const { return value(QStringLiteral("doubleClickApply")).toBool(); }
    double scrollSpeed() const {
        return qBound(kScrollSpeedMin, value(QStringLiteral("scrollSpeed")).toDouble(), kScrollSpeedMax);
    }

    void setEnableScrollMask(bool enabled) { setValue(QStringLiteral("enableScrollMask"), enabled); }
    void setEnableGridWarpAnimation(bool enabled) { setValue(QStringLiteral("enableGridWarpAnimation"), enabled); }
    void setPerformanceMode(bool enabled) { setValue(QStringLiteral("performanceMode"), enabled); }
    void setTransparentUi(bool enabled) { setValue(QStringLiteral("transparentUi"), enabled); }
    void setUiTransparency(int percent) { setValue(QStringLiteral("uiTransparency"), percent); }
    void setDynamicUiTheme(bool enabled) { setValue(QStringLiteral("dynamicUiTheme"), enabled); }
    void setDynamicSidebarTheme(bool enabled) { setValue(QStringLiteral("dynamicSidebarTheme"), enabled); }
    void setLanguage(const QString &code) { setValue(QStringLiteral("language"), code); }
    void setDoubleClickApply(bool enabled) { setValue(QStringLiteral("doubleClickApply"), enabled); }
    void setScrollSpeed(double speed) { setValue(QStringLiteral("scrollSpeed"), speed); }

    Q_INVOKABLE void load();
    Q_INVOKABLE QVariant value(const QString &key) const;
    Q_INVOKABLE void setValue(const QString &key, const QVariant &value);
    Q_INVOKABLE void preview(const QString &key, const QVariant &value);

  signals:
    void loaded();
    void valueChanged(const QString &key, const QVariant &value);
    void valueSaved(const QString &key);
    void saveFailed(const QString &key, const QString &reason);
    void enableScrollMaskChanged();
    void enableGridWarpAnimationChanged();
    void performanceModeChanged();
    void transparentUiChanged();
    void uiTransparencyChanged();
    void dynamicUiThemeChanged();
    void dynamicSidebarThemeChanged();
    void languageChanged();
    void doubleClickApplyChanged();
    void scrollSpeedChanged();

  private:
    void applyConfig(const QJsonObject &config);
    void storeLocal(const QString &key, const QVariant &value);
    void sendUpdate(const QString &key, const QVariant &value);
    void sendLanguage(const QString &code);

    BackendClient *m_client;
    QVariantMap m_values;
};
