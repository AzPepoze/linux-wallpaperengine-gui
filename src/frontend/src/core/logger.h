#pragma once

#include <QColor>
#include <QString>
#include <QTime>
#include <QtGlobal>

#include <functional>

namespace Logger {

using Sink = std::function<void(QtMsgType type, const QString &category, const QString &message)>;

void install();
void addSink(Sink sink);
QString formatLine(QtMsgType type, const QString &category, const QString &message, const QTime &time, bool color);
quint32 fnv1a32(const QString &text);
QString shortCategory(const QString &category);
QColor categoryColor(const QString &category);
QString categoryAnsiPrefix(const QString &category);

} // namespace Logger
