#include "playlist_model.h"
#include "log_categories.h"

#include "backend_client.h"

#include <QJsonArray>
#include <QPointer>
#include <QRegularExpression>

#include <algorithm>
#include <utility>

// ============================
// Config
// ============================

namespace {

constexpr char kGetPlaylists[] = "get-playlists";
constexpr char kCreatePlaylist[] = "create-playlist";
constexpr char kRenamePlaylist[] = "rename-playlist";
constexpr char kDeletePlaylist[] = "delete-playlist";
constexpr char kUpdateWallpapers[] = "update-playlist-wallpapers";
constexpr char kStartPlaylist[] = "start-playlist";
constexpr char kStopPlaylist[] = "stop-playlist";
constexpr char kUpdateInterval[] = "update-playlist-interval";
constexpr char kGetStatus[] = "get-playlist-status";
constexpr char kGetBasePath[] = "get-wallpaper-base-path";
constexpr char kGlobalScreen[] = "Global";
constexpr char kWallpaperEngineAppId[] = "431960";
constexpr char kBuiltinFolder[] = "defaultprojects";
constexpr char kEditorFolder[] = "myprojects";
constexpr double kSecondsPerMinute = 60.0;
constexpr qint64 kPermanentFailureCooldownMs = 30000;
constexpr char kConfigNotFound[] = "Wallpaper Engine configuration not found";
constexpr char kTypeSuccess[] = "success";
constexpr char kTypeInfo[] = "info";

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

QString screenKey(bool cloneMode, const QString &screen) {
    return cloneMode ? QString::fromLatin1(kGlobalScreen) : screen;
}

QRegularExpression knownRootPattern() {
    return QRegularExpression(
        QStringLiteral("(?:%1|%2|%3)[\\\\/]([^\\\\/]+)[\\\\/]")
            .arg(QLatin1String(kWallpaperEngineAppId), QLatin1String(kBuiltinFolder), QLatin1String(kEditorFolder)));
}

QRegularExpression parentFolderPattern() {
    return QRegularExpression(QStringLiteral("([^\\\\/]+)[\\\\/][^\\\\/]+$"));
}

QString withoutTrailingSlashes(QString path) {
    while (path.endsWith(QLatin1Char('/')) || path.endsWith(QLatin1Char('\\'))) {
        path.chop(1);
    }
    return path.replace(QLatin1Char('\\'), QLatin1Char('/'));
}

} // namespace

// ============================
// Main logic
// ============================

PlaylistModel::PlaylistModel(BackendClient *client, QObject *parent) : QAbstractListModel(parent), m_client(client) {
    if (m_client) {
        connect(m_client, &BackendClient::connectedChanged, this, [this] {
            if (m_client->isConnected()) {
                clearPermanentFailure();
            }
        });
    }
}

int PlaylistModel::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : m_playlists.size();
}

QVariant PlaylistModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() >= m_playlists.size()) {
        return {};
    }
    const PlaylistItem &playlist = m_playlists.at(index.row());
    switch (role) {
    case NameRole:
        return playlist.name;
    case ItemsRole:
        return playlist.items;
    case CountRole:
        return playlist.items.size();
    }
    return {};
}

QHash<int, QByteArray> PlaylistModel::roleNames() const {
    return {
        {NameRole, "name"},
        {ItemsRole, "items"},
        {CountRole, "count"},
    };
}

int PlaylistModel::count() const {
    return m_playlists.size();
}

bool PlaylistModel::configMissing() const {
    return m_permanentFailure;
}

QVariantMap PlaylistModel::find(const QString &name) const {
    for (const PlaylistItem &playlist : m_playlists) {
        if (playlist.name == name) {
            return {{QStringLiteral("name"), playlist.name},
                    {QStringLiteral("items"), playlist.items},
                    {QStringLiteral("intervalMinutes"), playlist.intervalMinutes}};
        }
    }
    return {};
}

QString PlaylistModel::wallpaperIdFromItem(const QString &itemPath) const {
    const QRegularExpressionMatch known = knownRootPattern().match(itemPath);
    if (known.hasMatch()) {
        return known.captured(1);
    }
    // In a folder the user added, the wallpaper is the file's own folder.
    return parentFolderPattern().match(itemPath).captured(1);
}

QVariantList PlaylistModel::summaries() const {
    QVariantList list;
    for (const PlaylistItem &playlist : m_playlists) {
        list.append(QVariantMap{{QStringLiteral("name"), playlist.name},
                                {QStringLiteral("count"), static_cast<int>(playlist.items.size())}});
    }
    return list;
}

void PlaylistModel::reload() {
    if (m_permanentFailure && m_permanentFailureClock.isValid()
        && m_permanentFailureClock.elapsed() < kPermanentFailureCooldownMs) {
        return;
    }
    fetchPlaylists();
}

void PlaylistModel::clearPermanentFailure() {
    setPermanentFailure(false);
    m_permanentFailureError.clear();
    m_permanentFailureClock.invalidate();
}

void PlaylistModel::setPermanentFailure(bool failed) {
    if (m_permanentFailure == failed) {
        return;
    }
    m_permanentFailure = failed;
    emit configMissingChanged();
}

void PlaylistModel::fetchPlaylists() {
    QPointer<PlaylistModel> self(this);
    m_client->call(kGetPlaylists, {}, [self](QJsonValue result, QString error) {
        if (!self) {
            return;
        }
        if (!error.isEmpty() && error.contains(QLatin1StringView(kConfigNotFound))) {
            if (self->m_permanentFailureError != error) {
                qCWarning(lcWallpaper) << kGetPlaylists << "failed:" << error;
                self->m_permanentFailureError = error;
            }
            self->setPermanentFailure(true);
            self->m_permanentFailureClock.start();
            self->setPlaylists({});
            return;
        }
        self->clearPermanentFailure();
        if (!succeeded(kGetPlaylists, error)) {
            self->setPlaylists({});
            return;
        }
        QList<PlaylistItem> playlists;
        for (const QJsonValue &entry : result.toObject().value(QStringLiteral("playlists")).toArray()) {
            const QJsonObject object = entry.toObject();
            const double delaySeconds =
                object.value(QStringLiteral("settings")).toObject().value(QStringLiteral("delay")).toDouble();
            playlists.append(PlaylistItem{object.value(QStringLiteral("name")).toString(),
                                          stringList(object.value(QStringLiteral("items"))),
                                          delaySeconds / kSecondsPerMinute});
        }
        self->setPlaylists(std::move(playlists));
    });
}

void PlaylistModel::create(const QString &name) {
    mutateThen(kCreatePlaylist, QJsonObject{{QStringLiteral("name"), name}},
               QStringLiteral("Failed to create playlist"), QString());
}

void PlaylistModel::rename(const QString &oldName, const QString &newName) {
    mutate(kRenamePlaylist, QJsonObject{{QStringLiteral("oldName"), oldName}, {QStringLiteral("newName"), newName}},
           QStringLiteral("Failed to rename playlist"));
}

void PlaylistModel::remove(const QString &name) {
    mutate(kDeletePlaylist, QJsonObject{{QStringLiteral("name"), name}}, QStringLiteral("Failed to delete playlist"));
}

void PlaylistModel::setItems(const QString &name, const QStringList &items) {
    QJsonArray array;
    for (const QString &item : items) {
        array.append(item);
    }
    mutate(kUpdateWallpapers, QJsonObject{{QStringLiteral("name"), name}, {QStringLiteral("items"), array}},
           QStringLiteral("Failed to update playlist"));
}

void PlaylistModel::toggleWallpaper(const QString &playlistName, const QString &folderName, const QString &folderPath,
                                    const QString &file) {
    const QVariantMap current = find(playlistName);
    if (current.isEmpty()) {
        return;
    }
    const QStringList currentItems = current.value(QStringLiteral("items")).toStringList();
    const QString marker = QLatin1Char('/') + folderName + QLatin1Char('/');
    const QString wallpaperFile = file == QLatin1String("scene.json") ? QStringLiteral("scene.pkg") : file;

    auto apply = [this, playlistName, currentItems, marker, wallpaperFile](const QString &folder) {
        QStringList next = currentItems;
        const bool alreadyIn = std::any_of(currentItems.cbegin(), currentItems.cend(),
                                           [&marker](const QString &item) { return item.contains(marker); });
        if (alreadyIn) {
            next.erase(std::remove_if(next.begin(), next.end(),
                                      [&marker](const QString &item) { return item.contains(marker); }),
                       next.end());
            emit noticed(QStringLiteral("Removed from %1").arg(playlistName), QLatin1String(kTypeInfo));
        } else {
            next.append(QStringLiteral("Z:%1/%2").arg(folder, wallpaperFile));
            emit noticed(QStringLiteral("Added to %1").arg(playlistName), QLatin1String(kTypeSuccess));
        }
        setItems(playlistName, next);
    };

    if (!folderPath.isEmpty()) {
        apply(withoutTrailingSlashes(folderPath));
        return;
    }
    QPointer<PlaylistModel> self(this);
    m_client->call(kGetBasePath, {}, [self, apply, folderName](QJsonValue result, QString error) {
        if (!self || !succeeded(kGetBasePath, error)) {
            if (self) {
                emit self->errorOccurred(QStringLiteral("Failed to update playlist"));
            }
            return;
        }
        const QString base = withoutTrailingSlashes(result.toString());
        if (base.isEmpty()) {
            emit self->errorOccurred(QStringLiteral("Could not determine wallpaper directory"));
            return;
        }
        apply(base + QLatin1Char('/') + folderName);
    });
}

void PlaylistModel::removeItem(const QString &name, int index) {
    const QVariantMap current = find(name);
    QStringList items = current.value(QStringLiteral("items")).toStringList();
    if (index < 0 || index >= items.size()) {
        return;
    }
    items.removeAt(index);
    setItems(name, items);
}

void PlaylistModel::start(const QString &name, double intervalMinutes, bool cloneMode, const QString &screen) {
    const QJsonObject params{
        {QStringLiteral("playlistName"), name},
        {QStringLiteral("intervalMinutes"), intervalMinutes},
        {QStringLiteral("screenName"), screenKey(cloneMode, screen)},
    };
    mutate(kStartPlaylist, params, QStringLiteral("Failed to start playlist"));
}

void PlaylistModel::stop(bool cloneMode, const QString &screen) {
    mutate(kStopPlaylist, QJsonObject{{QStringLiteral("screenName"), screenKey(cloneMode, screen)}},
           QStringLiteral("Failed to stop playlist"));
}

void PlaylistModel::updateInterval(const QString &name, double intervalMinutes, bool cloneMode, const QString &screen) {
    const QJsonObject params{
        {QStringLiteral("playlistName"), name},
        {QStringLiteral("intervalMinutes"), intervalMinutes},
        {QStringLiteral("screenName"), screenKey(cloneMode, screen)},
    };
    m_client->call(kUpdateInterval, params, [](QJsonValue, QString error) { succeeded(kUpdateInterval, error); });
}

void PlaylistModel::refreshStatus() {
    QPointer<PlaylistModel> self(this);
    m_client->call(kGetStatus, {}, [self](QJsonValue result, QString error) {
        if (self && succeeded(kGetStatus, error)) {
            emit self->statusChanged(result.toObject().value(QStringLiteral("status")).toObject().toVariantMap());
        }
    });
}

void PlaylistModel::setPlaylists(QList<PlaylistItem> playlists) {
    beginResetModel();
    m_playlists = std::move(playlists);
    endResetModel();
    emit playlistsChanged();
}

void PlaylistModel::mutate(const char *method, const QJsonObject &params, const QString &failure) {
    mutateThen(method, params, failure, QString());
}

void PlaylistModel::mutateThen(const char *method, const QJsonObject &params, const QString &failure,
                               const QString &notice) {
    QPointer<PlaylistModel> self(this);
    m_client->call(method, params, [self, method, failure, notice](QJsonValue, QString error) {
        if (!self) {
            return;
        }
        if (!succeeded(method, error)) {
            emit self->errorOccurred(QStringLiteral("%1: %2").arg(failure, error));
            return;
        }
        if (!notice.isEmpty()) {
            emit self->noticed(notice, QLatin1String(kTypeSuccess));
        }
        self->fetchPlaylists();
    });
}
