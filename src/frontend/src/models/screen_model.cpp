#include "screen_model.h"
#include "log_categories.h"

#include "backend_client.h"

#include <QJsonArray>
#include <QJsonObject>
#include <QPointer>

#include <memory>

#include <utility>

// ============================
// Config
// ============================

namespace {

constexpr char kGetScreens[] = "get-screens";
constexpr char kGetConfig[] = "get-config";
constexpr char kSetWallpaper[] = "set-wallpaper";
constexpr char kToggleClone[] = "toggle-clone-mode";
constexpr char kToggleSpan[] = "toggle-span-mode";
constexpr char kClearAll[] = "clear-all-wallpapers";
constexpr char kScreensChanged[] = "screens-changed";
constexpr int kMinSpanScreens = 2;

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
    for (const QJsonValue &screen : result.toObject().value(QStringLiteral("screens")).toArray()) {
        names.append(screen.toString());
    }
    return names;
}

QList<ScreenItem> mergeAssignments(const QStringList &connected, const QJsonArray &assignments) {
    QList<ScreenItem> screens;
    for (const QString &name : connected) {
        screens.append(ScreenItem{name, QString()});
    }
    for (const QJsonValue &entry : assignments) {
        const QJsonObject object = entry.toObject();
        const QString name = object.value(QStringLiteral("name")).toString();
        for (ScreenItem &screen : screens) {
            if (screen.name == name) {
                screen.wallpaper = object.value(QStringLiteral("wallpaper")).toString();
            }
        }
    }
    return screens;
}

QJsonObject withGlobalWallpaper(QJsonObject params, const QVariant &globalWallpaper) {
    if (globalWallpaper.isValid()) {
        params.insert(QStringLiteral("globalWallpaper"), QJsonValue::fromVariant(globalWallpaper));
    }
    return params;
}

} // namespace

// ============================
// Main logic
// ============================

ScreenModel::ScreenModel(BackendClient *client, QObject *parent) : QAbstractListModel(parent), m_client(client) {
    connect(m_client, &BackendClient::backendEvent, this, [this](const QString &method, const QJsonValue &) {
        if (method == QLatin1String(kScreensChanged)) {
            refresh();
        }
    });
}

int ScreenModel::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : m_screens.size();
}

QVariant ScreenModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() >= m_screens.size()) {
        return {};
    }
    const ScreenItem &screen = m_screens.at(index.row());
    switch (role) {
    case NameRole:
        return screen.name;
    case WallpaperRole:
        return screen.wallpaper;
    case SelectedRole:
        return screen.name == m_selectedScreen;
    }
    return {};
}

QHash<int, QByteArray> ScreenModel::roleNames() const {
    return {
        {NameRole, "name"},
        {WallpaperRole, "wallpaper"},
        {SelectedRole, "selected"},
    };
}

int ScreenModel::count() const {
    return m_screens.size();
}

QString ScreenModel::selectedScreen() const {
    return m_selectedScreen;
}

void ScreenModel::setSelectedScreen(const QString &name) {
    if (m_selectedScreen == name) {
        return;
    }
    m_selectedScreen = name;
    if (!m_screens.isEmpty()) {
        emit dataChanged(index(0), index(m_screens.size() - 1), {SelectedRole});
    }
    emit selectedScreenChanged();
}

bool ScreenModel::cloneMode() const {
    return m_cloneMode;
}

bool ScreenModel::spanMode() const {
    return m_spanMode;
}

QStringList ScreenModel::names() const {
    QStringList list;
    for (const ScreenItem &screen : m_screens) {
        list.append(screen.name);
    }
    return list;
}

void ScreenModel::refresh() {
    QPointer<ScreenModel> self(this);
    m_client->call(kGetScreens, {}, [self](QJsonValue result, QString error) {
        if (!self || !succeeded(kGetScreens, error)) {
            return;
        }
        const QStringList connected = screenNames(result);
        self->m_client->call(kGetConfig, {}, [self, connected](QJsonValue config, QString configError) {
            if (!self) {
                return;
            }
            const QJsonObject object = config.toObject();
            if (succeeded(kGetConfig, configError)) {
                self->setModes(object.value(QStringLiteral("cloneMode")).toBool(),
                               object.value(QStringLiteral("spanMode")).toBool());
            }
            self->setScreens(mergeAssignments(connected, object.value(QStringLiteral("screens")).toArray()));
        });
    });
}

struct ScreenModel::PendingApply {
    int left = 0;
    QString error;
};

void ScreenModel::applyToScreens(const QString &id, const QStringList &screens, const QString &target) {
    if (screens.isEmpty()) {
        emit applyFailed(id, target, QStringLiteral("no display found"));
        return;
    }
    const auto pending = std::make_shared<PendingApply>();
    pending->left = screens.size();
    QPointer<ScreenModel> self(this);
    for (const QString &screen : screens) {
        const QJsonObject params{
            {QStringLiteral("id"), id},
            {QStringLiteral("screen"), screen},
        };
        m_client->call(kSetWallpaper, params, [self, id, screen, target, pending](QJsonValue, QString error) {
            if (succeeded(kSetWallpaper, error)) {
                if (self) {
                    self->assign({screen}, id);
                }
            } else if (pending->error.isEmpty()) {
                pending->error = error;
            }
            if (--pending->left > 0 || !self) {
                return;
            }
            if (pending->error.isEmpty()) {
                emit self->applied(id, target);
            } else {
                emit self->applyFailed(id, target, pending->error);
            }
        });
    }
}

void ScreenModel::apply(const QString &id, const QString &targetScreen) {
    const bool wholeSet = (m_cloneMode || m_spanMode) && targetScreen.isEmpty();
    if (wholeSet) {
        applyToScreens(id, names(), QStringLiteral("all displays"));
        return;
    }
    QString screen = targetScreen.isEmpty() ? m_selectedScreen : targetScreen;
    if (screen.isEmpty() && !m_screens.isEmpty()) {
        screen = m_screens.first().name;
        setSelectedScreen(screen);
    }
    applyToScreens(id, screen.isEmpty() ? QStringList() : QStringList{screen}, screen);
}

void ScreenModel::toggleCloneMode(bool enabled, const QVariant &globalWallpaper) {
    QPointer<ScreenModel> self(this);
    const QJsonObject params = withGlobalWallpaper(QJsonObject{{QStringLiteral("enabled"), enabled}}, globalWallpaper);
    m_client->call(kToggleClone, params, [self](QJsonValue, QString error) {
        if (self && succeeded(kToggleClone, error)) {
            self->refresh();
        } else if (self) {
            self->reportFailure(kToggleClone, error);
        }
    });
}

void ScreenModel::toggleSpanMode(bool enabled, const QVariant &globalWallpaper) {
    if (enabled && m_screens.size() < kMinSpanScreens) {
        emit errorOccurred(QStringLiteral("Screen span requires at least 2 connected displays."));
        return;
    }
    QPointer<ScreenModel> self(this);
    const QJsonObject params = withGlobalWallpaper(QJsonObject{{QStringLiteral("enabled"), enabled}}, globalWallpaper);
    m_client->call(kToggleSpan, params, [self](QJsonValue, QString error) {
        if (!self) {
            return;
        }
        if (!error.isEmpty()) {
            self->reportFailure(kToggleSpan, error);
        }
        self->refresh();
    });
}

void ScreenModel::clearAll() {
    QPointer<ScreenModel> self(this);
    m_client->call(kClearAll, {}, [self](QJsonValue, QString error) {
        if (self && succeeded(kClearAll, error)) {
            self->refresh();
        }
    });
}

void ScreenModel::setScreens(QList<ScreenItem> screens) {
    beginResetModel();
    m_screens = std::move(screens);
    endResetModel();
    emit screensChanged();
    ensureSelection();
}

void ScreenModel::setModes(bool clone, bool span) {
    if (m_cloneMode == clone && m_spanMode == span) {
        return;
    }
    m_cloneMode = clone;
    m_spanMode = span;
    emit modesChanged();
}

void ScreenModel::assign(const QStringList &targets, const QString &id) {
    for (int row = 0; row < m_screens.size(); ++row) {
        if (targets.contains(m_screens[row].name)) {
            m_screens[row].wallpaper = id;
            emit dataChanged(index(row), index(row), {WallpaperRole});
        }
    }
}

void ScreenModel::reportFailure(const QString &method, const QString &error) {
    qCWarning(lcWallpaper) << method << "failed:" << error;
    emit errorOccurred(error);
}

void ScreenModel::ensureSelection() {
    const QStringList list = names();
    if (list.isEmpty()) {
        setSelectedScreen(QString());
        return;
    }
    if (!list.contains(m_selectedScreen)) {
        setSelectedScreen(list.first());
    }
}
