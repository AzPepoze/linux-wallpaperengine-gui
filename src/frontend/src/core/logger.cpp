#include "logger.h"

#include <QColor>
#include <QLatin1StringView>
#include <QMutex>
#include <QList>
#include <QMutexLocker>
#include <QtCore/qtenvironmentvariables.h>

#include <cstdio>
#include <cstdlib>

#include <unistd.h>

// ============================
// Config
// ============================

namespace {

constexpr quint32 kFnvOffsetBasis = 2166136261u;
constexpr quint32 kFnvPrime = 16777619u;
constexpr int kHueDegrees = 360;
constexpr double kCategorySaturation = 0.45;
constexpr double kCategoryLightness = 0.75;
constexpr char kTimeFormat[] = "HH:mm:ss.zzz";
constexpr char kAnsiRgbFormat[] = "\x1b[38;2;%1;%2;%3m";
constexpr char kAnsiReset[] = "\x1b[0m";
constexpr char kNoColorVariable[] = "NO_COLOR";
constexpr char kDefaultCategory[] = "default";
constexpr char kCategoryPrefix[] = "lwpe_gui.";

} // namespace

// ============================
// State
// ============================

namespace {

QMutex g_writeMutex;
QMutex g_sinkMutex;
QList<Logger::Sink> g_sinks;
bool g_useColor = false;

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString levelName(QtMsgType type) {
    switch (type) {
    case QtDebugMsg:
        return QStringLiteral("DEBUG");
    case QtInfoMsg:
        return QStringLiteral("INFO");
    case QtWarningMsg:
        return QStringLiteral("WARN");
    case QtCriticalMsg:
        return QStringLiteral("ERROR");
    case QtFatalMsg:
        return QStringLiteral("FATAL");
    }
    return QStringLiteral("LOG");
}

QString colorizedCategory(const QString &category) {
    return Logger::categoryAnsiPrefix(category) + QLatin1Char('[') + category + QLatin1Char(']')
           + QLatin1StringView(kAnsiReset);
}

bool colorAllowed() {
    return isatty(STDERR_FILENO) == 1 && !qEnvironmentVariableIsSet(kNoColorVariable);
}

void writeLine(const QString &line) {
    const QByteArray bytes = line.toUtf8();
    QMutexLocker locker(&g_writeMutex);
    std::fwrite(bytes.constData(), 1, static_cast<size_t>(bytes.size()), stderr);
    std::fputc('\n', stderr);
    std::fflush(stderr);
}

void handleMessage(QtMsgType type, const QMessageLogContext &context, const QString &message) {
    const QString category = QString::fromLatin1(context.category ? context.category : kDefaultCategory);
    writeLine(Logger::formatLine(type, category, message, QTime::currentTime(), g_useColor));
    QMutexLocker sinkLocker(&g_sinkMutex);
    const QList<Logger::Sink> sinks = g_sinks;
    sinkLocker.unlock();
    for (const Logger::Sink &sink : sinks) {
        sink(type, category, message);
    }
    if (type == QtFatalMsg) {
        std::abort();
    }
}

} // namespace

// ============================
// Main logic
// ============================

namespace Logger {

void install() {
    g_useColor = colorAllowed();
    qInstallMessageHandler(handleMessage);
}

void addSink(Sink sink) {
    QMutexLocker locker(&g_sinkMutex);
    g_sinks.append(std::move(sink));
}

QString formatLine(QtMsgType type, const QString &category, const QString &message, const QTime &time, bool color) {
    const QString tag = color ? colorizedCategory(category) : QLatin1Char('[') + category + QLatin1Char(']');
    return time.toString(QLatin1StringView(kTimeFormat)) + QLatin1Char(' ') + levelName(type) + QLatin1Char(' ') + tag
           + QLatin1Char(' ') + message;
}

quint32 fnv1a32(const QString &text) {
    quint32 hash = kFnvOffsetBasis;
    const QByteArray bytes = text.toUtf8();
    for (const char byte : bytes) {
        hash ^= static_cast<quint8>(byte);
        hash *= kFnvPrime;
    }
    return hash;
}

QString shortCategory(const QString &category) {
    QString name = category;
    if (name.startsWith(QLatin1StringView(kCategoryPrefix), Qt::CaseInsensitive)) {
        name = name.mid(static_cast<qsizetype>(sizeof(kCategoryPrefix) - 1));
    }
    if (name.isEmpty()) {
        return {};
    }
    name[0] = name.at(0).toUpper();
    return name;
}

QColor categoryColor(const QString &category) {
    const double hue = static_cast<double>(fnv1a32(category) % kHueDegrees) / kHueDegrees;
    return QColor::fromHslF(hue, kCategorySaturation, kCategoryLightness).toRgb();
}

QString categoryAnsiPrefix(const QString &category) {
    const QColor color = categoryColor(category);
    return QString::fromLatin1(kAnsiRgbFormat).arg(color.red()).arg(color.green()).arg(color.blue());
}

} // namespace Logger
