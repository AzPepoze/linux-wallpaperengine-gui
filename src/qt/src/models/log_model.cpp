#include "log_model.h"

#include "backend_client.h"
#include "logger.h"

#include <QClipboard>
#include <QDateTime>
#include <QFile>
#include <QGuiApplication>
#include <QJsonObject>
#include <QPointer>
#include <QRegularExpression>
#include <QSettings>
#include <QStringList>
#include <QTextStream>

// ============================
// Config
// ============================

namespace {

const QString kLogEventMethod = QStringLiteral("log");
const QString kWrapTextKey = QStringLiteral("log_viewer_wrap_text");
const QString kClearAllType = QStringLiteral("clearAll");
const QString kLogType = QStringLiteral("log");
const QString kErrorType = QStringLiteral("error");
const QString kWarnType = QStringLiteral("warn");
const QString kWallpaperType = QStringLiteral("wallpaper");
const QString kElectronType = QStringLiteral("electron");
const QString kErrorPrefix = QStringLiteral("ERROR: ");
const QString kWarningPrefix = QStringLiteral("WARNING: ");
const QString kFatalPrefix = QStringLiteral("FATAL: ");
const QString kBackendPrefix = QStringLiteral("[Backend] ");
const QString kElectronPrefix = QStringLiteral("[Electron] ");
const QString kWallpaperPrefix = QStringLiteral("[Wallpaper] ");
const QString kTimestampFormat = QStringLiteral("yyyy/MM/dd HH:mm:ss");
const QString kAllLevels = QStringLiteral("all");
const QString kLevelInfo = QStringLiteral("info");
const QString kLevelSuccess = QStringLiteral("success");
const QString kLevelWarning = QStringLiteral("warning");
const QString kLevelError = QStringLiteral("error");
const QString kSourceBackend = QStringLiteral("backend");
const QString kSourceFrontend = QStringLiteral("frontend");
const QString kSourceWallpaper = QStringLiteral("wallpaper");

const QRegularExpression kTimestampPattern(
    QStringLiteral(R"(^(\d{4}/\d{2}/\d{2}) (\d{2}:\d{2}:\d{2})\s?(.*)$)"));
const QRegularExpression kPrefixPattern(QStringLiteral(R"(^\[(Backend|Electron|Wallpaper|Frontend)\]\s?(.*)$)"),
                                        QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kErrorPattern(QStringLiteral(R"(\b(FATAL|ERROR|Failed|Error)\b)"),
                                       QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kWarningPattern(QStringLiteral(R"(\b(WARNING|WARN|Warning)\b)"),
                                         QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kSuccessPattern(QStringLiteral(R"(\b(SUCCESS|OK|Success|Started|Connected)\b)"));

} // namespace

// ============================
// Helpers
// ============================

namespace {

constexpr int kSourceCount = 3;

int indexOf(LogSource source) {
    return static_cast<int>(source);
}

QString levelOf(const QString &message) {
    if (message.contains(kErrorPattern)) {
        return kLevelError;
    }
    if (message.contains(kWarningPattern)) {
        return kLevelWarning;
    }
    if (message.contains(kSuccessPattern)) {
        return kLevelSuccess;
    }
    return kLevelInfo;
}

LogEntry parseEntry(LogSource source, const QString &raw) {
    LogEntry entry;
    entry.source = source;
    entry.raw = raw;

    QString rest = raw;
    const QRegularExpressionMatch timestampMatch = kTimestampPattern.match(raw);
    if (timestampMatch.hasMatch()) {
        entry.dateOnly = timestampMatch.captured(1);
        entry.timeOnly = timestampMatch.captured(2);
        entry.timestamp = entry.dateOnly + QLatin1Char(' ') + entry.timeOnly;
        rest = timestampMatch.captured(3);
    }

    entry.message = rest;
    const QRegularExpressionMatch prefixMatch = kPrefixPattern.match(rest);
    if (prefixMatch.hasMatch()) {
        entry.prefix = prefixMatch.captured(1);
        entry.message = prefixMatch.captured(2);
    }
    entry.level = levelOf(entry.message);
    return entry;
}

QString frontendPrefix(QtMsgType type) {
    switch (type) {
    case QtCriticalMsg:
        return kErrorPrefix;
    case QtWarningMsg:
        return kWarningPrefix;
    case QtFatalMsg:
        return kFatalPrefix;
    case QtDebugMsg:
    case QtInfoMsg:
        break;
    }
    return {};
}

QString timestampNow() {
    return QDateTime::currentDateTime().toString(kTimestampFormat);
}

} // namespace

// ============================
// Main logic
// ============================

LogModel::LogModel(BackendClient *client, QObject *parent) : QAbstractListModel(parent) {
    if (client) {
        connect(client, &BackendClient::event, this, &LogModel::handleEvent);
    }
    installFrontendSink();
}

void LogModel::installFrontendSink() {
    const QPointer<LogModel> target(this);
    Logger::addSink([target](QtMsgType type, const QString &, const QString &message) {
        if (!target) {
            return;
        }
        const QString text = frontendPrefix(type) + message;
        QMetaObject::invokeMethod(target.data(), [target, text] {
            if (target) {
                target->appendText(LogSource::Frontend, text);
            }
        });
    });
}

int LogModel::rowCount(const QModelIndex &parent) const {
    if (parent.isValid()) {
        return 0;
    }
    return static_cast<int>(m_entries.size());
}

QVariant LogModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_entries.size()) {
        return {};
    }
    const LogEntry &entry = m_entries.at(index.row());
    switch (role) {
    case SourceRole:
        return sourceName(entry.source);
    case RawRole:
        return entry.raw;
    case TimestampRole:
        return entry.timestamp;
    case TimeOnlyRole:
        return entry.timeOnly;
    case DateOnlyRole:
        return entry.dateOnly;
    case PrefixRole:
        return entry.prefix;
    case LevelRole:
        return entry.level;
    case MessageRole:
        return entry.message;
    default:
        return {};
    }
}

QHash<int, QByteArray> LogModel::roleNames() const {
    return {
        {SourceRole, "source"},         {RawRole, "raw"},         {TimestampRole, "timestamp"},
        {TimeOnlyRole, "timeOnly"},     {DateOnlyRole, "dateOnly"}, {PrefixRole, "prefix"},
        {LevelRole, "level"},           {MessageRole, "message"},
    };
}

int LogModel::backendCount() const {
    return countFor(LogSource::Backend);
}

int LogModel::frontendCount() const {
    return countFor(LogSource::Frontend);
}

int LogModel::wallpaperCount() const {
    return countFor(LogSource::Wallpaper);
}

int LogModel::countFor(LogSource source) const {
    return m_counts[indexOf(source)];
}

const LogEntry &LogModel::entryAt(int row) const {
    return m_entries.at(row);
}

QString LogModel::sourceName(LogSource source) {
    switch (source) {
    case LogSource::Backend:
        return kSourceBackend;
    case LogSource::Frontend:
        return kSourceFrontend;
    case LogSource::Wallpaper:
        return kSourceWallpaper;
    }
    return {};
}

void LogModel::appendText(LogSource source, const QString &text) {
    const QString stamp = timestampNow();
    for (const QString &line : text.split(QLatin1Char('\n'))) {
        if (line.trimmed().isEmpty()) {
            continue;
        }
        appendEntry(parseEntry(source, stamp + QLatin1Char(' ') + line));
    }
}

void LogModel::appendEntry(const LogEntry &entry) {
    if (countFor(entry.source) >= kLogMaxLinesPerSource) {
        removeOldest(entry.source);
    }

    int row = static_cast<int>(m_entries.size());
    while (row > 0 && m_entries.at(row - 1).timestamp > entry.timestamp) {
        --row;
    }

    beginInsertRows(QModelIndex(), row, row);
    m_entries.insert(row, entry);
    endInsertRows();
    setCount(entry.source, countFor(entry.source) + 1);
}

void LogModel::removeOldest(LogSource source) {
    for (int row = 0; row < m_entries.size(); ++row) {
        if (m_entries.at(row).source != source) {
            continue;
        }
        beginRemoveRows(QModelIndex(), row, row);
        m_entries.removeAt(row);
        endRemoveRows();
        setCount(source, countFor(source) - 1);
        return;
    }
}

void LogModel::setCount(LogSource source, int count) {
    const int index = indexOf(source);
    if (m_counts[index] == count) {
        return;
    }
    m_counts[index] = count;
    emit countsChanged();
}

void LogModel::clearAll() {
    beginResetModel();
    m_entries.clear();
    for (int index = 0; index < kSourceCount; ++index) {
        m_counts[index] = 0;
    }
    endResetModel();
    emit countsChanged();
}

void LogModel::handleEvent(const QString &method, const QJsonValue &params) {
    if (method != kLogEventMethod) {
        return;
    }
    const QJsonObject payload = params.toObject();
    handleBackendLog(payload.value(QStringLiteral("type")).toString(),
                     payload.value(QStringLiteral("message")).toString());
}

void LogModel::handleBackendLog(const QString &type, const QString &message) {
    if (type == kClearAllType) {
        clearAll();
    } else if (type == kLogType) {
        appendText(LogSource::Frontend, message);
    } else if (type == kErrorType) {
        appendText(LogSource::Frontend, kErrorPrefix + message);
    } else if (type == kWarnType) {
        appendText(LogSource::Frontend, kWarningPrefix + message);
    } else if (type == kWallpaperType) {
        appendText(LogSource::Wallpaper, kWallpaperPrefix + message);
    } else if (type == kElectronType) {
        appendText(LogSource::Backend, kElectronPrefix + message);
    } else {
        appendText(LogSource::Backend, kBackendPrefix + message);
    }
}

LogFilterModel::LogFilterModel(LogModel *store, QObject *parent)
    : QSortFilterProxyModel(parent), m_store(store) {
    setSourceModel(store);
    QSettings settings;
    m_wrapText = settings.value(kWrapTextKey, true).toBool();

    connect(store, &LogModel::countsChanged, this, &LogFilterModel::countsChanged);
    connect(this, &QAbstractItemModel::rowsInserted, this, &LogFilterModel::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &LogFilterModel::countChanged);
    connect(this, &QAbstractItemModel::modelReset, this, &LogFilterModel::countChanged);
    connect(this, &QAbstractItemModel::layoutChanged, this, &LogFilterModel::countChanged);
}

int LogFilterModel::count() const {
    return rowCount();
}

int LogFilterModel::backendCount() const {
    return m_store->backendCount();
}

int LogFilterModel::frontendCount() const {
    return m_store->frontendCount();
}

int LogFilterModel::wallpaperCount() const {
    return m_store->wallpaperCount();
}

void LogFilterModel::setShowBackend(bool shown) {
    if (m_showBackend == shown) {
        return;
    }
    m_showBackend = shown;
    refilter();
    emit filtersChanged();
}

void LogFilterModel::setShowFrontend(bool shown) {
    if (m_showFrontend == shown) {
        return;
    }
    m_showFrontend = shown;
    refilter();
    emit filtersChanged();
}

void LogFilterModel::setShowWallpaper(bool shown) {
    if (m_showWallpaper == shown) {
        return;
    }
    m_showWallpaper = shown;
    refilter();
    emit filtersChanged();
}

void LogFilterModel::setLevelFilter(const QString &level) {
    if (m_levelFilter == level) {
        return;
    }
    m_levelFilter = level;
    refilter();
    emit filtersChanged();
}

void LogFilterModel::setSearchText(const QString &text) {
    if (m_searchText == text) {
        return;
    }
    m_searchText = text;
    refilter();
    emit filtersChanged();
}

void LogFilterModel::setWrapText(bool wrap) {
    if (m_wrapText == wrap) {
        return;
    }
    m_wrapText = wrap;
    QSettings settings;
    settings.setValue(kWrapTextKey, wrap);
    emit wrapTextChanged();
}

bool LogFilterModel::filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const {
    Q_UNUSED(sourceParent)
    const LogEntry &entry = m_store->entryAt(sourceRow);
    if (!sourceShown(entry.source)) {
        return false;
    }
    if (m_levelFilter != kAllLevels && entry.level != m_levelFilter) {
        return false;
    }
    return m_searchText.isEmpty() || entry.raw.contains(m_searchText, Qt::CaseInsensitive);
}

void LogFilterModel::clearAll() {
    m_store->clearAll();
}

void LogFilterModel::copyFiltered() const {
    QGuiApplication::clipboard()->setText(filteredText());
}

bool LogFilterModel::exportFiltered(const QUrl &file) const {
    QFile output(file.toLocalFile());
    if (!output.open(QIODevice::WriteOnly | QIODevice::Text)) {
        return false;
    }
    QTextStream stream(&output);
    stream << filteredText();
    return output.error() == QFileDevice::NoError;
}

void LogFilterModel::refilter() {
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    beginFilterChange();
    endFilterChange();
#else
    invalidateFilter();
#endif
}

bool LogFilterModel::sourceShown(LogSource source) const {
    switch (source) {
    case LogSource::Backend:
        return m_showBackend;
    case LogSource::Frontend:
        return m_showFrontend;
    case LogSource::Wallpaper:
        return m_showWallpaper;
    }
    return false;
}

QString LogFilterModel::filteredText() const {
    QStringList lines;
    lines.reserve(rowCount());
    for (int row = 0; row < rowCount(); ++row) {
        lines.append(index(row, 0).data(LogModel::RawRole).toString());
    }
    return lines.join(QLatin1Char('\n'));
}
