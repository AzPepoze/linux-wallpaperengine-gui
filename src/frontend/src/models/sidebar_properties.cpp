#include "sidebar_properties.h"

#include "backend_client.h"
#include "log_categories.h"
#include "markup_convert.h"

#include <QFutureWatcher>
#include <QJsonArray>
#include <QPointer>
#include <QRegularExpression>
#include <QTimer>
#include <QtConcurrentRun>
#include <algorithm>

// ============================
// Config
// ============================

namespace {

constexpr char kGetConfig[] = "get-config";
constexpr char kGetProjectData[] = "get-wallpaper-project-data";
constexpr char kSaveProperty[] = "save-wallpaper-property";
constexpr char kResetProperty[] = "reset-wallpaper-property";
constexpr char kResetProperties[] = "reset-wallpaper-properties";
constexpr char kConfigProperties[] = "wallpaperProperties";
constexpr char kSchemeColor[] = "schemecolor";
constexpr char kSchemeColorLabel[] = "Theme Color";
constexpr int kLongLabelLength = 30;
constexpr double kDefaultMin = 0.0;
constexpr double kDefaultMax = 1.0;
constexpr double kDefaultStep = 0.01;
constexpr int kInsertBatchSize = 16;
constexpr int kInsertBatchIntervalMs = 16;

const QStringList kInlineTypes{QStringLiteral("boolean"), QStringLiteral("combolist")};

const QRegularExpression kBigHeaderTag(QStringLiteral("<(h[1-6]|hr|big|img|p|div|center|br)\\b"),
                                       QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kPureHeaderStart(QStringLiteral("^<(hr|h[1-6]|big|img)\\b"),
                                          QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kAnyTag(QStringLiteral("<[^>]*>"));

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString normalizedType(const QString &type) {
    if (type == QLatin1String("bool")) {
        return QStringLiteral("boolean");
    }
    if (type == QLatin1String("combo")) {
        return QStringLiteral("combolist");
    }
    return type.isEmpty() ? QStringLiteral("unknown") : type;
}

QString scalarText(const QJsonValue &value) {
    if (value.isBool()) {
        return value.toBool() ? QStringLiteral("1") : QStringLiteral("0");
    }
    if (value.isDouble()) {
        return QString::number(value.toDouble());
    }
    if (value.isString()) {
        return value.toString();
    }
    return {};
}

QVariantMap option(const QString &label, const QString &value) {
    return QVariantMap{{QStringLiteral("label"), label}, {QStringLiteral("value"), value}};
}

QVariantList parseOptions(const QJsonValue &raw) {
    QVariantList options;
    if (raw.isArray()) {
        for (const QJsonValue &entry : raw.toArray()) {
            const QJsonObject object = entry.toObject();
            QString label = scalarText(object.value(QStringLiteral("label")));
            if (label.isEmpty()) {
                label = scalarText(object.value(QStringLiteral("text")));
            }
            const QString value = scalarText(object.value(QStringLiteral("value")));
            if (label.isEmpty()) {
                label = value;
            }
            options.append(option(label, value));
        }
    } else if (raw.isObject()) {
        const QJsonObject object = raw.toObject();
        for (auto it = object.constBegin(); it != object.constEnd(); ++it) {
            options.append(option(it.key(), scalarText(it.value())));
        }
    }
    return options;
}

bool isStackedType(const QString &type) {
    return !kInlineTypes.contains(type);
}

bool isNoteType(const QString &type) {
    return type == QLatin1String("group") || type == QLatin1String("text");
}

QString stripTags(const QString &text) {
    QString plain = text;
    return plain.remove(kAnyTag).trimmed();
}

PropertyItem parseItem(const QString &name, const QJsonObject &data) {
    PropertyItem item;
    item.name = name;
    item.type = normalizedType(data.value(QStringLiteral("type")).toString());
    const QString description = data.value(QStringLiteral("text")).toString();
    const QString text = description.isEmpty() ? name : description;
    item.value = scalarText(data.value(QStringLiteral("value")));
    item.min = data.contains(QStringLiteral("min")) ? data.value(QStringLiteral("min")).toDouble() : kDefaultMin;
    item.max = data.contains(QStringLiteral("max")) ? data.value(QStringLiteral("max")).toDouble() : kDefaultMax;
    item.step = data.contains(QStringLiteral("step")) ? data.value(QStringLiteral("step")).toDouble() : kDefaultStep;
    item.options = parseOptions(data.value(QStringLiteral("options")));

    const LabelParts parts = labelParts(name, text);
    item.headerMarkdown = markupToMarkdown(parts.header);
    item.labelMarkdown =
        markupToMarkdown(parts.label.isEmpty() && name != QLatin1String(kSchemeColor) ? name : parts.label);
    item.noteMarkdown = isNoteType(item.type) ? markupToMarkdown(text) : QString();
    item.showRow = !parts.pureHeader && (!parts.label.isEmpty() || name == QLatin1String(kSchemeColor));
    item.stacked = !parts.header.isEmpty() || parts.label.length() > kLongLabelLength || isStackedType(item.type);
    return item;
}

} // namespace

// ============================
// Main logic
// ============================

LabelParts labelParts(const QString &name, const QString &description) {
    if (name == QLatin1String(kSchemeColor)) {
        return LabelParts{{}, QString::fromLatin1(kSchemeColorLabel), false};
    }
    const QString text = description.trimmed();
    if (!text.startsWith(QLatin1Char('<'))) {
        return LabelParts{{}, description, false};
    }
    if (kBigHeaderTag.match(text).hasMatch()) {
        const bool pure = stripTags(text).isEmpty() || kPureHeaderStart.match(text).hasMatch();
        if (pure) {
            return LabelParts{text, {}, true};
        }
    }
    return LabelParts{{}, description, false};
}

QList<PropertyItem> parseProperties(const QJsonObject &raw) {
    QList<PropertyItem> items;
    for (auto it = raw.constBegin(); it != raw.constEnd(); ++it) {
        items.append(parseItem(it.key(), it.value().toObject()));
    }
    std::stable_sort(items.begin(), items.end(), [&raw](const PropertyItem &a, const PropertyItem &b) {
        const int orderA = raw.value(a.name).toObject().value(QStringLiteral("order")).toInt();
        const int orderB = raw.value(b.name).toObject().value(QStringLiteral("order")).toInt();
        return orderA < orderB;
    });
    return items;
}

WallpaperPropertyModel::WallpaperPropertyModel(BackendClient *client, QObject *parent)
    : QAbstractListModel(parent), m_client(client) {}

int WallpaperPropertyModel::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : m_items.size();
}

QVariant WallpaperPropertyModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() >= m_items.size()) {
        return {};
    }
    const PropertyItem &item = m_items.at(index.row());
    switch (role) {
    case NameRole:
        return item.name;
    case TypeRole:
        return item.type;
    case HeaderRole:
        return item.headerMarkdown;
    case LabelRole:
        return item.labelMarkdown;
    case NoteRole:
        return item.noteMarkdown;
    case ShowRowRole:
        return item.showRow;
    case StackedRole:
        return item.stacked;
    case ValueRole:
        return item.hasSaved ? item.savedValue : item.value;
    case HasSavedRole:
        return item.hasSaved;
    case MinRole:
        return item.min;
    case MaxRole:
        return item.max;
    case StepRole:
        return item.step;
    case OptionsRole:
        return item.options;
    }
    return {};
}

QHash<int, QByteArray> WallpaperPropertyModel::roleNames() const {
    return {
        {NameRole, "name"},         {TypeRole, "type"},       {HeaderRole, "header"},   {LabelRole, "label"},
        {NoteRole, "note"},         {ShowRowRole, "showRow"}, {StackedRole, "stacked"}, {ValueRole, "value"},
        {HasSavedRole, "hasSaved"}, {MinRole, "min"},         {MaxRole, "max"},         {StepRole, "step"},
        {OptionsRole, "options"},
    };
}

int WallpaperPropertyModel::count() const {
    return m_items.size();
}

bool WallpaperPropertyModel::loading() const {
    return m_loading;
}

bool WallpaperPropertyModel::hasSavedValues() const {
    return !m_saved.isEmpty();
}

QString WallpaperPropertyModel::wallpaperId() const {
    return m_wallpaperId;
}

void WallpaperPropertyModel::load(const QString &wallpaperId) {
    const quint64 request = ++m_requestSeq;
    QPointer<WallpaperPropertyModel> self(this);
    if (m_wallpaperId != wallpaperId) {
        m_wallpaperId = wallpaperId;
        emit wallpaperIdChanged();
    }
    m_batchScheduled = false;
    m_pendingItems.clear();
    if (!m_items.isEmpty()) {
        beginResetModel();
        m_items.clear();
        endResetModel();
        emit countChanged();
    }
    if (!m_saved.isEmpty()) {
        m_saved.clear();
        emit savedChanged();
    }
    setLoading(true);
    m_pendingReplies = 2;
    m_client->call(kGetConfig, {}, [self, request](QJsonValue result, QString error) {
        if (self) {
            self->handleConfig(request, result, error);
        }
    });
    m_client->call(kGetProjectData, QJsonObject{{QStringLiteral("id"), wallpaperId}},
                   [self, request](QJsonValue result, QString error) {
                       if (self) {
                           self->handleProperties(request, result, error);
                       }
                   });
}

void WallpaperPropertyModel::setValue(const QString &key, const QString &value) {
    m_saved.insert(key, value);
    applySaved();
    QPointer<WallpaperPropertyModel> self(this);
    const QJsonObject params{
        {QStringLiteral("id"), m_wallpaperId},
        {QStringLiteral("key"), key},
        {QStringLiteral("value"), value},
    };
    m_client->call(kSaveProperty, params, [self](QJsonValue, QString error) {
        if (self && !error.isEmpty()) {
            self->reportFailure(kSaveProperty, error);
        }
    });
}

void WallpaperPropertyModel::resetValue(const QString &key) {
    m_saved.remove(key);
    applySaved();
    QPointer<WallpaperPropertyModel> self(this);
    const QJsonObject params{
        {QStringLiteral("id"), m_wallpaperId},
        {QStringLiteral("key"), key},
    };
    m_client->call(kResetProperty, params, [self](QJsonValue, QString error) {
        if (self && !error.isEmpty()) {
            self->reportFailure(kResetProperty, error);
        }
    });
}

void WallpaperPropertyModel::resetAll() {
    m_saved.clear();
    applySaved();
    QPointer<WallpaperPropertyModel> self(this);
    m_client->call(kResetProperties, QJsonObject{{QStringLiteral("id"), m_wallpaperId}},
                   [self](QJsonValue, QString error) {
                       if (self && !error.isEmpty()) {
                           self->reportFailure(kResetProperties, error);
                       }
                   });
}

void WallpaperPropertyModel::handleConfig(quint64 request, const QJsonValue &result, const QString &error) {
    if (request != m_requestSeq) {
        return;
    }
    if (error.isEmpty()) {
        m_saved = result.toObject()
                      .value(QLatin1String(kConfigProperties))
                      .toObject()
                      .value(m_wallpaperId)
                      .toObject()
                      .toVariantMap();
    } else {
        qCWarning(lcWallpaper) << kGetConfig << "failed:" << error;
        m_saved.clear();
    }
    finishLoad(request);
}

void WallpaperPropertyModel::handleProperties(quint64 request, const QJsonValue &result, const QString &error) {
    if (request != m_requestSeq) {
        return;
    }
    const QJsonObject reply = result.toObject();
    if (!error.isEmpty()) {
        reportFailure(kGetProjectData, error);
        finishLoad(request);
        return;
    }
    if (!reply.value(QStringLiteral("success")).toBool()) {
        finishLoad(request);
        return;
    }
    const QJsonObject rawProperties = reply.value(QStringLiteral("properties")).toObject();
    QPointer<WallpaperPropertyModel> self(this);
    auto *watcher = new QFutureWatcher<QList<PropertyItem>>(this);
    connect(watcher, &QFutureWatcher<QList<PropertyItem>>::finished, this, [self, watcher, request] {
        const QList<PropertyItem> parsed = watcher->result();
        watcher->deleteLater();
        if (!self || request != self->m_requestSeq) {
            return;
        }
        self->m_pendingItems = parsed;
        self->finishLoad(request);
    });
    watcher->setFuture(QtConcurrent::run([rawProperties] { return parseProperties(rawProperties); }));
}

void WallpaperPropertyModel::finishLoad(quint64 request) {
    if (request != m_requestSeq) {
        return;
    }
    if (--m_pendingReplies > 0) {
        return;
    }
    for (PropertyItem &item : m_pendingItems) {
        const QString key = item.name;
        item.hasSaved = m_saved.contains(key);
        item.savedValue = item.hasSaved ? m_saved.value(key).toString() : QString();
    }
    emit savedChanged();
    insertNextBatch(request);
}

void WallpaperPropertyModel::insertNextBatch(quint64 request) {
    if (request != m_requestSeq) {
        return;
    }
    if (m_pendingItems.isEmpty()) {
        emit countChanged();
        setLoading(false);
        return;
    }
    const int count = std::min(kInsertBatchSize, static_cast<int>(m_pendingItems.size()));
    const int startRow = m_items.size();
    beginInsertRows(QModelIndex(), startRow, startRow + count - 1);
    for (int i = 0; i < count; ++i) {
        m_items.append(m_pendingItems.takeFirst());
    }
    endInsertRows();
    if (m_pendingItems.isEmpty()) {
        emit countChanged();
        setLoading(false);
        return;
    }
    scheduleNextBatch(request);
}

void WallpaperPropertyModel::scheduleNextBatch(quint64 request) {
    if (m_batchScheduled) {
        return;
    }
    m_batchScheduled = true;
    QPointer<WallpaperPropertyModel> self(this);
    QTimer::singleShot(kInsertBatchIntervalMs, this, [self, request] {
        if (!self) {
            return;
        }
        self->m_batchScheduled = false;
        self->insertNextBatch(request);
    });
}

void WallpaperPropertyModel::setLoading(bool loading) {
    if (m_loading == loading) {
        return;
    }
    m_loading = loading;
    emit loadingChanged();
}

void WallpaperPropertyModel::applySaved() {
    for (int row = 0; row < m_items.size(); ++row) {
        PropertyItem &item = m_items[row];
        const QString key = item.name;
        item.hasSaved = m_saved.contains(key);
        item.savedValue = item.hasSaved ? m_saved.value(key).toString() : QString();
    }
    if (!m_items.isEmpty()) {
        emit dataChanged(index(0), index(m_items.size() - 1), {ValueRole, HasSavedRole});
    }
    emit savedChanged();
}

void WallpaperPropertyModel::reportFailure(const QString &method, const QString &error) {
    qCWarning(lcWallpaper) << method << "failed:" << error;
    emit errorOccurred(error);
}
