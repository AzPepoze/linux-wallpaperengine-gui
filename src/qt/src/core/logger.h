#pragma once

#include <QString>
#include <QTime>
#include <QtGlobal>

namespace Logger {

void install();
QString formatLine(QtMsgType type, const QString &category, const QString &message, const QTime &time,
                   bool color);
quint32 fnv1a32(const QString &text);
QString categoryAnsiPrefix(const QString &category);

} // namespace Logger
