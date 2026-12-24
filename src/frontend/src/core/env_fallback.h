#pragma once

#include <QString>
#include <QtCore/qtenvironmentvariables.h>

inline QString envWithLegacyFallback(const char *name, const char *legacyName) {
    const QString value = qEnvironmentVariable(name);
    return value.isEmpty() ? qEnvironmentVariable(legacyName) : value;
}
