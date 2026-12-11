#pragma once

#include "i18n.h"

#include <QCoreApplication>
#include <QQmlEngine>
#include <QSettings>
#include <QTemporaryDir>

// ============================
// Helpers
// ============================

namespace filter_env {

inline QTemporaryDir &settingsDir() {
    static QTemporaryDir dir;
    return dir;
}

inline I18n &appI18n() {
    static I18n instance;
    return instance;
}

// Keeps Navigation's QSettings writes out of the user's config.
inline void isolateSettings() {
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, settingsDir().path());
    QCoreApplication::setOrganizationName(QStringLiteral("lwpe-gui-filter-tests"));
    QCoreApplication::setApplicationName(QStringLiteral("lwpe-gui-filter-tests"));
}

// Layout's Strings.qml imports LwpeGui.App for I18n, which only the app binary provides.
inline void registerAppModule() {
    qmlRegisterSingletonInstance("LwpeGui.App", 1, 0, "I18n", &appI18n());
}

} // namespace filter_env
