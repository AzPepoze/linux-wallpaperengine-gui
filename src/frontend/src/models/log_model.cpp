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
#include <QTextDocument>
#include <QTextStream>

#include <algorithm>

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
const QString kFrontendType = QStringLiteral("frontend");
const QString kQtType = QStringLiteral("qt");
const QString kErrorPrefix = QStringLiteral("ERROR: ");
const QString kWarningPrefix = QStringLiteral("WARNING: ");
const QString kFatalPrefix = QStringLiteral("FATAL: ");
const QString kBackendPrefix = QStringLiteral("[Backend] ");
const QString kFrontendPrefix = QStringLiteral("[Frontend] ");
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
const QString kCategoryBackend = QStringLiteral("Backend");
const QString kCategoryFrontend = QStringLiteral("Frontend");
const QString kCategoryWallpaper = QStringLiteral("Wallpaper");
const QString kCategoryUi = QStringLiteral("UI");
const QString kLevelWarn = QStringLiteral("warn");
const QString kLevelFatal = QStringLiteral("fatal");

const QRegularExpression kTimestampPattern(QStringLiteral(R"(^(\d{4}/\d{2}/\d{2}) (\d{2}:\d{2}:\d{2})\s?(.*)$)"));
const QRegularExpression kPrefixPattern(QStringLiteral(R"(^\[([^\]]+)\]\s?(.*)$)"),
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

QString normalizedLevel(const QString &level) {
    const QString lowered = level.toLower();
    if (lowered == kLevelError || lowered == kLevelFatal) {
        return kLevelError;
    }
    if (lowered == kLevelWarning || lowered == kLevelWarn) {
        return kLevelWarning;
    }
    if (lowered == kLevelSuccess) {
        return kLevelSuccess;
    }
    return {};
}

QString defaultCategory(LogSource source) {
    switch (source) {
    case LogSource::Backend:
        return kCategoryBackend;
    case LogSource::Frontend:
        return kCategoryFrontend;
    case LogSource::Wallpaper:
        return kCategoryWallpaper;
    }
    return {};
}

LogEntry parseEntry(LogSource source, const QString &raw, const QString &category, const QString &level) {
    LogEntry entry;
    entry.source = source;
    entry.raw = raw;
    entry.category = category;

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
        if (entry.category.isEmpty()) {
            entry.category = prefixMatch.captured(1);
        }
        entry.message = prefixMatch.captured(2);
    }
    if (entry.category.isEmpty()) {
        entry.category = defaultCategory(source);
    }
    const QString explicitLevel = normalizedLevel(level);
    entry.level = explicitLevel.isEmpty() ? levelOf(entry.message) : explicitLevel;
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

QString frontendLevel(QtMsgType type) {
    switch (type) {
    case QtCriticalMsg:
    case QtFatalMsg:
        return kLevelError;
    case QtWarningMsg:
        return kLevelWarning;
    case QtDebugMsg:
    case QtInfoMsg:
        break;
    }
    return {};
}

QString timestampNow() {
    return QDateTime::currentDateTime().toString(kTimestampFormat);
}

// Matches the text positions of the QML TextEdit, which renders the message as rich text.
QString plainMessageText(const QString &message) {
    QTextDocument document;
    document.setHtml(message.toHtmlEscaped());
    return document.toPlainText();
}

} // namespace

// ============================
// Main logic
// ============================

LogModel::LogModel(BackendClient *client, QObject *parent) : QAbstractListModel(parent) {
    if (client) {
        connect(client, &BackendClient::backendEvent, this, &LogModel::handleEvent);
    }
    installFrontendSink();
}

void LogModel::installFrontendSink() {
    const QPointer<LogModel> target(this);
    Logger::addSink([target](QtMsgType type, const QString &category, const QString &message) {
        if (!target) {
            return;
        }
        const QString text = frontendPrefix(type) + message;
        const QString shortName = Logger::shortCategory(category);
        const QString level = frontendLevel(type);
        QMetaObject::invokeMethod(target.data(), [target, text, shortName, level] {
            if (target) {
                target->appendText(LogSource::Frontend, text, shortName, level);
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
    case CategoryRole:
        return entry.category;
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
        {SourceRole, "source"},     {RawRole, "raw"},           {TimestampRole, "timestamp"},
        {TimeOnlyRole, "timeOnly"}, {DateOnlyRole, "dateOnly"}, {PrefixRole, "prefix"},
        {CategoryRole, "category"}, {LevelRole, "level"},       {MessageRole, "message"},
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

void LogModel::appendText(LogSource source, const QString &text, const QString &category, const QString &level) {
    const QString stamp = timestampNow();
    for (const QString &line : text.split(QLatin1Char('\n'))) {
        if (line.trimmed().isEmpty()) {
            continue;
        }
        appendEntry(parseEntry(source, stamp + QLatin1Char(' ') + line, category, level));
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
    handleBackendLog(
        payload.value(QStringLiteral("type")).toString(), payload.value(QStringLiteral("category")).toString(),
        payload.value(QStringLiteral("level")).toString(), payload.value(QStringLiteral("message")).toString());
}

void LogModel::handleBackendLog(const QString &type, const QString &category, const QString &level,
                                const QString &message) {
    const QString bracket = category.isEmpty() ? QString() : QLatin1Char('[') + category + QStringLiteral("] ");
    if (type == kClearAllType) {
        clearAll();
    } else if (type == kLogType) {
        appendText(LogSource::Frontend, bracket.isEmpty() ? message : bracket + message, category, level);
    } else if (type == kErrorType) {
        appendText(LogSource::Backend, (bracket.isEmpty() ? kBackendPrefix : bracket) + kErrorPrefix + message,
                   category.isEmpty() ? kCategoryBackend : category, kLevelError);
    } else if (type == kWarnType) {
        appendText(LogSource::Backend, (bracket.isEmpty() ? kBackendPrefix : bracket) + kWarningPrefix + message,
                   category.isEmpty() ? kCategoryBackend : category, kLevelWarning);
    } else if (type == kWallpaperType) {
        appendText(LogSource::Wallpaper, bracket.isEmpty() ? kWallpaperPrefix + message : bracket + message,
                   category.isEmpty() ? kCategoryWallpaper : category, level);
    } else if (type == kFrontendType) {
        appendText(LogSource::Frontend, bracket.isEmpty() ? kFrontendPrefix + message : bracket + message,
                   category.isEmpty() ? kCategoryFrontend : category, level);
    } else if (type == kQtType) {
        appendText(LogSource::Frontend,
                   bracket.isEmpty() ? QLatin1Char('[') + kCategoryUi + QStringLiteral("] ") + message
                                     : bracket + message,
                   category.isEmpty() ? kCategoryUi : category, level);
    } else {
        appendText(LogSource::Backend, bracket.isEmpty() ? kBackendPrefix + message : bracket + message,
                   category.isEmpty() ? kCategoryBackend : category, level);
    }
}

LogFilterModel::LogFilterModel(LogModel *store, QObject *parent) : QSortFilterProxyModel(parent), m_store(store) {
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
    copyText(filteredText());
}

void LogFilterModel::copyText(const QString &text) const {
    QGuiApplication::clipboard()->setText(text);
}

QString LogFilterModel::selectedText(int startRow, int startPos, int endRow, int endPos) const {
    const int lastRow = rowCount() - 1;
    if (lastRow < 0) {
        return {};
    }
    if (startRow > endRow || (startRow == endRow && startPos > endPos)) {
        std::swap(startRow, endRow);
        std::swap(startPos, endPos);
    }
    startRow = std::clamp(startRow, 0, lastRow);
    endRow = std::clamp(endRow, 0, lastRow);

    QStringList lines;
    for (int row = startRow; row <= endRow; ++row) {
        const QString text = plainMessageText(index(row, 0).data(LogModel::MessageRole).toString());
        const int length = text.length();
        const int from = row == startRow ? std::clamp(startPos, 0, length) : 0;
        const int to = row == endRow ? std::clamp(endPos, from, length) : length;
        lines.append(text.mid(from, to - from));
    }
    return lines.join(QLatin1Char('\n'));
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
