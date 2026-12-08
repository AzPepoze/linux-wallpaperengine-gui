#include "wallpaper_model.h"
#include "log_categories.h"

#include "backend_client.h"

#include <QJsonArray>
#include <QJsonObject>
#include <QJsonValue>
#include <QPointer>

#include <algorithm>
#include <utility>

// ============================
// Config
// ============================

namespace {

constexpr char kLoadWallpapers[] = "load-wallpapers";
constexpr char kGetScreens[] = "get-screens";
constexpr char kGetConfig[] = "get-config";
constexpr char kWriteConfig[] = "write-config";
constexpr char kApplyWallpapers[] = "apply-wallpapers";
constexpr char kThumbnailReady[] = "thumbnail-ready";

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

QStringList screenNames(const QJsonValue &result) {
    QStringList names;
    const QJsonArray screens = result.toObject().value(QStringLiteral("screens")).toArray();
    for (const QJsonValue &screen : screens) {
        names.append(screen.toString());
    }
    return names;
}

QJsonArray withScreenWallpapers(QJsonArray screens, const QStringList &names, const QString &wallpaper) {
    for (const QString &name : names) {
        bool found = false;
        for (int i = 0; i < screens.size() && !found; ++i) {
            QJsonObject screen = screens.at(i).toObject();
            if (screen.value(QStringLiteral("name")).toString() != name) {
                continue;
            }
            screen.insert(QStringLiteral("wallpaper"), wallpaper);
            screens.replace(i, screen);
            found = true;
        }
        if (!found) {
            screens.append(QJsonObject{
                {QStringLiteral("name"), name},
                {QStringLiteral("wallpaper"), wallpaper},
            });
        }
    }
    return screens;
}

QList<WallpaperItem> parseWallpapers(const QJsonObject &wallpapers, const QString &selectedId) {
    QList<WallpaperItem> items;
    for (auto it = wallpapers.constBegin(); it != wallpapers.constEnd(); ++it) {
        const QJsonObject entry = it.value().toObject();
        const QString projectTitle =
            entry.value(QStringLiteral("projectData")).toObject().value(QStringLiteral("title")).toString();

        WallpaperItem item;
        item.id = it.key();
        item.title = projectTitle.isEmpty() ? item.id : projectTitle;
        item.previewPath = entry.value(QStringLiteral("previewPath")).toString();
        item.thumbPath = entry.value(QStringLiteral("thumbPath")).toString();
        item.selected = item.id == selectedId;
        items.append(item);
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
    case SelectedRole:
        return item.selected;
    }
    return {};
}

QHash<int, QByteArray> WallpaperModel::roleNames() const {
    return {
        {IdRole, "id"},
        {TitleRole, "title"},
        {PreviewRole, "preview"},
        {SelectedRole, "selected"},
    };
}

int WallpaperModel::count() const {
    return m_items.size();
}

void WallpaperModel::reload() {
    QPointer<WallpaperModel> self(this);
    const QJsonObject params{{QStringLiteral("thumbSize"), m_thumbSize}};
    m_client->call(kLoadWallpapers, params, [self](QJsonValue result, QString error) {
        if (self && succeeded(kLoadWallpapers, error)) {
            const QJsonObject response = result.toObject();
            const QString selectedId = response.value(QStringLiteral("selectedWallpaper"))
                                           .toObject()
                                           .value(QStringLiteral("folderName"))
                                           .toString();
            self->setItems(
                parseWallpapers(response.value(QStringLiteral("wallpapers")).toObject(), selectedId));
        }
    });
}

void WallpaperModel::apply(const QString &id) {
    QPointer<WallpaperModel> self(this);
    m_client->call(kGetScreens, {}, [self, id](QJsonValue result, QString error) {
        if (self && succeeded(kGetScreens, error)) {
            self->applyToScreens(id, screenNames(result));
        }
    });
}

void WallpaperModel::setItems(QList<WallpaperItem> items) {
    beginResetModel();
    m_items = std::move(items);
    endResetModel();
    emit countChanged();
}

void WallpaperModel::applyToScreens(const QString &id, const QStringList &screens) {
    if (screens.isEmpty()) {
        qCWarning(lcWallpaper) << "Cannot apply wallpaper: no screens found";
        return;
    }
    QPointer<WallpaperModel> self(this);
    m_client->call(kGetConfig, {}, [self, id, screens](QJsonValue config, QString error) {
        if (self && succeeded(kGetConfig, error)) {
            self->saveScreenWallpapers(id, screens, config.toObject());
        }
    });
}

void WallpaperModel::saveScreenWallpapers(const QString &id, const QStringList &screens,
                                          const QJsonObject &config) {
    QJsonObject updated = config;
    updated.insert(QStringLiteral("screens"),
                   withScreenWallpapers(config.value(QStringLiteral("screens")).toArray(), screens, id));

    QPointer<WallpaperModel> self(this);
    m_client->call(kWriteConfig, updated, [self, id](QJsonValue, QString error) {
        if (self && succeeded(kWriteConfig, error)) {
            self->runApplyWallpapers(id);
        }
    });
}

void WallpaperModel::runApplyWallpapers(const QString &id) {
    QPointer<WallpaperModel> self(this);
    m_client->call(kApplyWallpapers, {}, [self, id](QJsonValue, QString error) {
        if (self && succeeded(kApplyWallpapers, error)) {
            self->markSelected(id);
        }
    });
}

void WallpaperModel::handleEvent(const QString &method, const QJsonValue &params) {
    if (method != QLatin1String(kThumbnailReady)) {
        return;
    }
    const QJsonObject payload = params.toObject();
    applyThumbnail(payload.value(QStringLiteral("id")).toString(),
                   payload.value(QStringLiteral("thumbPath")).toString());
}

void WallpaperModel::applyThumbnail(const QString &id, const QString &thumbPath) {
    for (int row = 0; row < m_items.size(); ++row) {
        WallpaperItem &item = m_items[row];
        if (item.id != id) {
            continue;
        }
        item.thumbPath = thumbPath;
        const QModelIndex modelIndex = index(row);
        emit dataChanged(modelIndex, modelIndex, {PreviewRole});
        return;
    }
}

void WallpaperModel::markSelected(const QString &id) {
    for (int row = 0; row < m_items.size(); ++row) {
        WallpaperItem &item = m_items[row];
        const bool selected = item.id == id;
        if (item.selected == selected) {
            continue;
        }
        item.selected = selected;
        const QModelIndex modelIndex = index(row);
        emit dataChanged(modelIndex, modelIndex, {SelectedRole});
    }
}
