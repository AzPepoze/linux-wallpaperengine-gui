#include "wallpaper_model.h"
#include "log_categories.h"

#include "backend_client.h"

#include <QJsonArray>
#include <QJsonObject>
#include <QJsonValue>
#include <QPointer>
#include <QTimer>

#include <algorithm>
#include <utility>

// ============================
// Config
// ============================

namespace {

constexpr char kLoadWallpapers[] = "load-wallpapers";
constexpr char kThumbnailReady[] = "thumbnail-ready";
constexpr char kWallpapersBatch[] = "wallpapers-batch";
constexpr char kGetFolderSize[] = "get-wallpaper-size";
// One screen of cards per frame, so the first batch paints before the rest are inserted.
constexpr int kInsertBatchSize = 24;
constexpr int kInsertBatchIntervalMs = 16;

} // namespace

// ============================
// Helpers
// ============================

namespace {

bool succeeded(const char *method, const QString &error) {
    if (error.isEmpty()) {
        return true;
    }
    qCWarning(lcWallpaper) << method << "failed:" << error;
    return false;
}

QStringList stringList(const QJsonValue &value) {
    QStringList list;
    for (const QJsonValue &entry : value.toArray()) {
        list.append(entry.toString());
    }
    return list;
}

int positiveInt(const QJsonObject &entry, const QString &key) {
    const int value = entry.value(key).toInt();
    return value > 0 ? value : 0;
}

void applyStripFields(WallpaperItem &item, const QJsonObject &entry) {
    item.stripPath = entry.value(QStringLiteral("stripPath")).toString();
    item.posterPath = entry.value(QStringLiteral("posterPath")).toString();
    item.stripFrameWidth = positiveInt(entry, QStringLiteral("stripFrameWidth"));
    item.stripFrameHeight = positiveInt(entry, QStringLiteral("stripFrameHeight"));
    item.stripCols = positiveInt(entry, QStringLiteral("stripCols"));
    item.stripFrameCount = positiveInt(entry, QStringLiteral("stripFrameCount"));
    item.stripFrameDurationMs = positiveInt(entry, QStringLiteral("stripFrameDurationMs"));
    // Loop count is not positive-only: -1 (play once) is meaningful, and a missing key / 0 means infinite.
    item.stripLoopCount = entry.value(QStringLiteral("stripLoopCount")).toInt();
}

QString flexibleText(const QJsonValue &value) {
    if (value.isDouble()) {
        return QString::number(static_cast<qint64>(value.toDouble()));
    }
    return value.toString();
}

bool isNumericFolder(const QString &folderName) {
    return !folderName.isEmpty()
           && std::all_of(folderName.cbegin(), folderName.cend(), [](QChar c) { return c.isDigit(); });
}

QString workshopIdFor(const QString &folderName, const QJsonObject &project) {
    const QString declared = flexibleText(project.value(QStringLiteral("workshopid")));
    if (!declared.isEmpty() || !isNumericFolder(folderName)) {
        return declared;
    }
    return folderName;
}

bool isWorkshopEntry(const QString &folderName, const QJsonObject &project) {
    return !workshopIdFor(folderName, project).isEmpty();
}

WallpaperItem parseItem(const QString &folderName, const QJsonObject &entry) {
    const QJsonObject project = entry.value(QStringLiteral("projectData")).toObject();
    const QString title = project.value(QStringLiteral("title")).toString();

    WallpaperItem item;
    item.id = folderName;
    item.title = title.isEmpty() ? folderName : title;
    item.previewPath = entry.value(QStringLiteral("previewPath")).toString();
    item.thumbPath = entry.value(QStringLiteral("thumbPath")).toString();
    applyStripFields(item, entry);
    item.folderPath = entry.value(QStringLiteral("folderPath")).toString();
    item.installDate = static_cast<qint64>(entry.value(QStringLiteral("installDate")).toDouble());
    item.type = project.value(QStringLiteral("type")).toString().toLower();
    item.contentRating = project.value(QStringLiteral("contentrating")).toString().toLower();
    item.tags = stringList(project.value(QStringLiteral("tags")));
    item.description = project.value(QStringLiteral("description")).toString();
    item.file = project.value(QStringLiteral("file")).toString();
    item.version = flexibleText(project.value(QStringLiteral("version")));
    item.workshopId = workshopIdFor(folderName, project);
    item.approved = project.value(QStringLiteral("approved")).toBool();
    item.isWorkshop = isWorkshopEntry(folderName, project);
    return item;
}

QList<WallpaperItem> parseWallpapers(const QJsonObject &wallpapers) {
    QList<WallpaperItem> items;
    items.reserve(wallpapers.size());
    for (auto it = wallpapers.constBegin(); it != wallpapers.constEnd(); ++it) {
        items.append(parseItem(it.key(), it.value().toObject()));
    }
    std::sort(items.begin(), items.end(), [](const WallpaperItem &a, const WallpaperItem &b) {
        return QString::compare(a.title, b.title, Qt::CaseInsensitive) < 0;
    });
    return items;
}

} // namespace

// ============================
// Main logic
// ============================

WallpaperModel::WallpaperModel(BackendClient *client, int thumbSize, QObject *parent)
    : QAbstractListModel(parent), m_client(client), m_thumbSize(thumbSize) {
    connect(m_client, &BackendClient::event, this, &WallpaperModel::handleEvent);
}

int WallpaperModel::rowCount(const QModelIndex &parent) const {
    if (parent.isValid()) {
        return 0;
    }
    return m_items.size();
}

QVariant WallpaperModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() >= m_items.size()) {
        return {};
    }

    const WallpaperItem &item = m_items.at(index.row());
    switch (role) {
    case IdRole:
        return item.id;
    case TitleRole:
        return item.title;
    case PreviewRole:
        return BackendClient::previewUrl(item.thumbPath.isEmpty() ? item.previewPath : item.thumbPath);
    case ActiveRole:
        return item.id == m_activeId;
    case TagsRole:
        return item.tags;
    case TypeRole:
        return item.type;
    case ContentRatingRole:
        return item.contentRating;
    case ApprovedRole:
        return item.approved;
    case WorkshopRole:
        return item.isWorkshop;
    case InstallDateRole:
        return QVariant::fromValue(item.installDate);
    case FolderPathRole:
        return item.folderPath;
    case PreviewIsThumbRole:
        return !item.thumbPath.isEmpty();
    case PosterRole:
        return BackendClient::previewUrl(!item.posterPath.isEmpty()
                                             ? item.posterPath
                                             : (item.thumbPath.isEmpty() ? item.previewPath : item.thumbPath));
    case StripRole:
        return BackendClient::previewUrl(item.stripPath);
    case StripFrameWidthRole:
        return item.stripFrameWidth;
    case StripFrameHeightRole:
        return item.stripFrameHeight;
    case StripColsRole:
        return item.stripCols;
    case StripFrameCountRole:
        return item.stripFrameCount;
    case StripFrameDurationMsRole:
        return item.stripFrameDurationMs;
    case StripLoopCountRole:
        return item.stripLoopCount;
    case DescriptionRole:
        return item.description;
    case FileRole:
        return item.file;
    case VersionRole:
        return item.version;
    case WorkshopIdRole:
        return item.workshopId;
    case FolderSizeRole:
        return QVariant::fromValue(item.folderSize);
    }
    return {};
}

QHash<int, QByteArray> WallpaperModel::roleNames() const {
    return {
        {IdRole, "folderId"},
        {TitleRole, "title"},
        {PreviewRole, "preview"},
        {ActiveRole, "active"},
        {TagsRole, "tags"},
        {TypeRole, "type"},
        {ContentRatingRole, "contentRating"},
        {ApprovedRole, "approved"},
        {WorkshopRole, "isWorkshop"},
        {InstallDateRole, "installDate"},
        {FolderPathRole, "folderPath"},
        {PreviewIsThumbRole, "previewIsThumb"},
        {PosterRole, "poster"},
        {StripRole, "strip"},
        {StripFrameWidthRole, "stripFrameWidth"},
        {StripFrameHeightRole, "stripFrameHeight"},
        {StripColsRole, "stripCols"},
        {StripFrameCountRole, "stripFrameCount"},
        {StripFrameDurationMsRole, "stripFrameDurationMs"},
        {StripLoopCountRole, "stripLoopCount"},
        {DescriptionRole, "description"},
        {FileRole, "file"},
        {VersionRole, "version"},
        {WorkshopIdRole, "workshopId"},
        {FolderSizeRole, "folderSize"},
    };
}

int WallpaperModel::count() const {
    return m_items.size();
}

const WallpaperItem *WallpaperModel::itemAt(int row) const {
    return row >= 0 && row < m_items.size() ? &m_items.at(row) : nullptr;
}

QString WallpaperModel::activeId() const {
    return m_activeId;
}

void WallpaperModel::setActiveId(const QString &id) {
    if (m_activeId == id) {
        return;
    }
    m_activeId = id;
    if (!m_items.isEmpty()) {
        emit dataChanged(index(0), index(m_items.size() - 1), {ActiveRole});
    }
    emit activeIdChanged();
}

bool WallpaperModel::workshopPathValid() const {
    return m_workshopPathValid;
}

bool WallpaperModel::wallpaperEnginePathValid() const {
    return m_wallpaperEnginePathValid;
}

bool WallpaperModel::loading() const {
    return m_loading;
}

QString WallpaperModel::error() const {
    return m_error;
}

void WallpaperModel::reload() {
    // Keep the current rows on screen while a refresh streams; a first load starts empty.
    m_refreshing = !m_items.isEmpty();
    resetStream();
    setLoadState(true, QString());
    // A reconnect or folder-watch reload can overtake an earlier request;
    // only the newest reply may refresh the list and the path-valid flags.
    const int generation = ++m_reloadGeneration;
    QPointer<WallpaperModel> self(this);
    const QJsonObject params{{QStringLiteral("thumbSize"), m_thumbSize}};
    m_client->call(kLoadWallpapers, params, [self, generation](QJsonValue result, QString error) {
        if (!self || generation != self->m_reloadGeneration) {
            return;
        }
        if (!succeeded(kLoadWallpapers, error)) {
            self->setLoadState(false, error);
            return;
        }
        const QJsonObject response = result.toObject();
        const QString selectedId = response.value(QStringLiteral("selectedWallpaper"))
                                       .toObject()
                                       .value(QStringLiteral("folderName"))
                                       .toString();
        self->setActiveId(selectedId);
        self->m_workshopPathValid = response.value(QStringLiteral("workshopPathValid")).toBool(true);
        self->m_wallpaperEnginePathValid = response.value(QStringLiteral("wallpaperEnginePathValid")).toBool(true);
        emit self->pathsChanged();
        self->m_streamId = response.value(QStringLiteral("streamId")).toInt();
    });
}

void WallpaperModel::loadFolderSize(const QString &id) {
    QPointer<WallpaperModel> self(this);
    const QJsonObject params{{QStringLiteral("id"), id}};
    m_client->call(kGetFolderSize, params, [self, id](QJsonValue result, QString error) {
        if (!self || !succeeded(kGetFolderSize, error)) {
            return;
        }
        self->applyFolderSize(id, static_cast<qint64>(result.toObject().value(QStringLiteral("size")).toDouble()));
    });
}

void WallpaperModel::applyFolderSize(const QString &id, qint64 size) {
    for (int row = 0; row < m_items.size(); ++row) {
        if (m_items[row].id != id) {
            continue;
        }
        m_items[row].folderSize = size;
        const QModelIndex modelIndex = index(row);
        emit dataChanged(modelIndex, modelIndex, {FolderSizeRole});
        return;
    }
    for (WallpaperItem &item : m_pendingItems) {
        if (item.id == id) {
            item.folderSize = size;
            return;
        }
    }
}

QString WallpaperModel::titleFor(const QString &id) const {
    for (const WallpaperItem &item : m_items) {
        if (item.id == id) {
            return item.title;
        }
    }
    for (const WallpaperItem &item : m_pendingItems) {
        if (item.id == id) {
            return item.title;
        }
    }
    return id;
}

void WallpaperModel::resetStream() {
    // Bumping the generation cancels any insert timer still queued for the old list.
    ++m_loadGeneration;
    m_pendingItems.clear();
    m_insertScheduled = false;
    m_streamId = 0;
    m_streamDone = false;
    m_streamError.clear();
}

void WallpaperModel::resetRows(QList<WallpaperItem> rows) {
    beginResetModel();
    m_items = std::move(rows);
    endResetModel();
    emit countChanged();
}

void WallpaperModel::insertNextBatch() {
    m_insertScheduled = false;
    if (m_pendingItems.isEmpty()) {
        if (m_streamDone) {
            setLoadState(false, m_streamError);
        }
        return;
    }
    const int batchSize = qMin(kInsertBatchSize, m_pendingItems.size());
    const int firstRow = m_items.size();
    beginInsertRows(QModelIndex(), firstRow, firstRow + batchSize - 1);
    for (int offset = 0; offset < batchSize; ++offset) {
        m_items.append(std::move(m_pendingItems[offset]));
    }
    m_pendingItems.erase(m_pendingItems.cbegin(), m_pendingItems.cbegin() + batchSize);
    endInsertRows();
    emit countChanged();
    if (!m_pendingItems.isEmpty()) {
        scheduleNextBatch();
    } else if (m_streamDone) {
        setLoadState(false, m_streamError);
    }
}

void WallpaperModel::scheduleNextBatch() {
    m_insertScheduled = true;
    const int generation = m_loadGeneration;
    QTimer::singleShot(kInsertBatchIntervalMs, this, [this, generation]() {
        if (generation == m_loadGeneration) {
            insertNextBatch();
        }
    });
}

void WallpaperModel::setLoadState(bool loading, const QString &error) {
    if (m_loading == loading && m_error == error) {
        return;
    }
    m_loading = loading;
    m_error = error;
    emit loadingChanged();
}

void WallpaperModel::handleEvent(const QString &method, const QJsonValue &params) {
    if (method == QLatin1String(kWallpapersBatch)) {
        handleWallpapersBatch(params.toObject());
        return;
    }
    if (method != QLatin1String(kThumbnailReady)) {
        return;
    }
    const QJsonObject payload = params.toObject();
    applyThumbnail(payload.value(QStringLiteral("id")).toString(), payload);
}

void WallpaperModel::handleWallpapersBatch(const QJsonObject &payload) {
    // Batches from an earlier load (or a load not yet answered) must not mix into this list.
    if (m_streamDone || payload.value(QStringLiteral("streamId")).toInt() != m_streamId) {
        return;
    }
    m_pendingItems.append(parseWallpapers(payload.value(QStringLiteral("wallpapers")).toObject()));
    if (payload.value(QStringLiteral("done")).toBool()) {
        m_streamDone = true;
        m_streamError = payload.value(QStringLiteral("error")).toString();
        succeeded(kWallpapersBatch, m_streamError);
    }
    if (m_refreshing) {
        if (m_streamDone) {
            m_refreshing = false;
            resetRows(std::exchange(m_pendingItems, {}));
            setLoadState(false, m_streamError);
        }
        return;
    }
    if (!m_insertScheduled) {
        insertNextBatch();
    }
}

void WallpaperModel::applyThumbnail(const QString &id, const QJsonObject &payload) {
    for (int row = 0; row < m_items.size(); ++row) {
        WallpaperItem &item = m_items[row];
        if (item.id != id) {
            continue;
        }
        applyThumbnailTo(item, payload);
        const QModelIndex modelIndex = index(row);
        emit dataChanged(modelIndex, modelIndex,
                         {PreviewRole, PreviewIsThumbRole, PosterRole, StripRole, StripFrameWidthRole,
                          StripFrameHeightRole, StripColsRole, StripFrameCountRole, StripFrameDurationMsRole,
                          StripLoopCountRole});
        return;
    }
    // Not inserted yet: mutate the pending item so its batch carries the thumbnail.
    for (WallpaperItem &item : m_pendingItems) {
        if (item.id == id) {
            applyThumbnailTo(item, payload);
            return;
        }
    }
}

void WallpaperModel::applyThumbnailTo(WallpaperItem &item, const QJsonObject &payload) {
    if (payload.contains(QStringLiteral("thumbPath"))) {
        item.thumbPath = payload.value(QStringLiteral("thumbPath")).toString();
    }
    if (payload.contains(QStringLiteral("stripPath")) || payload.contains(QStringLiteral("posterPath"))) {
        applyStripFields(item, payload);
    }
}
