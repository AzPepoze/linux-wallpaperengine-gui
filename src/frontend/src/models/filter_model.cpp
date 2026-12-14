#include "filter_model.h"
#include "log_categories.h"

#include "backend_client.h"

#include <QJsonObject>
#include <QPointer>

#include <algorithm>

// ============================
// Config
// ============================

namespace {

constexpr char kGetFilters[] = "get-installed-filters";
constexpr char kSaveFilters[] = "save-installed-filters";
constexpr char kGetWorkshopFilters[] = "get-workshop-filters";
constexpr char kSaveWorkshopFilters[] = "save-workshop-filters";
constexpr char kUnspecifiedTag[] = "unspecified";
constexpr char kSortDateDesc[] = "date-desc";
constexpr char kSortDateAsc[] = "date-asc";
constexpr char kSortNameDesc[] = "name-desc";
constexpr char kLocalTag[] = "local";
constexpr char kWorkshopTag[] = "workshop";
constexpr char kWallpaperTag[] = "wallpaper";
constexpr char kApprovedTag[] = "approved";
constexpr char kEveryone[] = "everyone";

const QStringList kCategories{
    QStringLiteral("tags"),           QStringLiteral("typetags"),     QStringLiteral("ratingtags"),
    QStringLiteral("resolutiontags"), QStringLiteral("categorytags"), QStringLiteral("sourcetags"),
    QStringLiteral("utilitytags"),
};

} // namespace

// ============================
// Helpers
// ============================

namespace {

QVariantMap tagMap(const QStringList &names, bool state) {
    QVariantMap map;
    for (const QString &name : names) {
        map.insert(name, state);
    }
    return map;
}

QString getMethodFor(FilterModel::Scope scope) {
    return scope == FilterModel::Scope::Workshop ? QString::fromLatin1(kGetWorkshopFilters)
                                                 : QString::fromLatin1(kGetFilters);
}

QString saveMethodFor(FilterModel::Scope scope) {
    return scope == FilterModel::Scope::Workshop ? QString::fromLatin1(kSaveWorkshopFilters)
                                                 : QString::fromLatin1(kSaveFilters);
}

QVariantMap defaultFilters(FilterModel::Scope scope) {
    const QStringList commonResolutions{
        QStringLiteral("1280 x 720"),
        QStringLiteral("1366 x 768"),
        QStringLiteral("1920 x 1080"),
        QStringLiteral("2560 x 1440"),
        QStringLiteral("3840 x 2160"),
        QStringLiteral("Dual 3840 x 1080"),
        QStringLiteral("Dual 5120 x 1440"),
        QStringLiteral("Dual 7680 x 2160"),
        QStringLiteral("Dual Standard Definition"),
        QStringLiteral("Dynamic resolution"),
        QStringLiteral("Other resolution"),
        QStringLiteral("Portrait 1080 x 1920"),
        QStringLiteral("Portrait 1440 x 2560"),
        QStringLiteral("Portrait 2160 x 3840"),
        QStringLiteral("Portrait 720 x 1280"),
        QStringLiteral("Portrait Standard Definition"),
        QStringLiteral("Standard Definition"),
        QStringLiteral("Triple 11520 x 2160"),
        QStringLiteral("Triple 4096 x 768"),
        QStringLiteral("Triple 5760 x 1080"),
        QStringLiteral("Triple 7680 x 1440"),
        QStringLiteral("Triple Standard Definition"),
        QStringLiteral("Ultrawide 2560 x 1080"),
        QStringLiteral("Ultrawide 3440 x 1440"),
        QStringLiteral("Ultrawide Standard Definition"),
    };
    const QStringList commonTags{
        QStringLiteral("Abstract"),   QStringLiteral("Animal"),     QStringLiteral("Anime"),
        QStringLiteral("CGI"),        QStringLiteral("Cartoon"),    QStringLiteral("Cyberpunk"),
        QStringLiteral("Fantasy"),    QStringLiteral("Game"),       QStringLiteral("Girls"),
        QStringLiteral("Guys"),       QStringLiteral("Landscape"),  QStringLiteral("MMD"),
        QStringLiteral("Medieval"),   QStringLiteral("Memes"),      QStringLiteral("Music"),
        QStringLiteral("Nature"),     QStringLiteral("Pixel art"),  QStringLiteral("Relaxing"),
        QStringLiteral("Retro"),      QStringLiteral("Sci-Fi"),     QStringLiteral("Sports"),
        QStringLiteral("Technology"), QStringLiteral("Television"), QStringLiteral("Vehicle"),
    };

    QVariantMap tags = tagMap(commonTags, true);
    tags.insert(QStringLiteral("Unspecified"), true);

    QVariantMap ratings = tagMap({QStringLiteral("Everyone")}, true);
    ratings.insert(QStringLiteral("Mature"), false);
    ratings.insert(QStringLiteral("Questionable"), false);

    QVariantMap filters{
        {QStringLiteral("categorytags"), tagMap({QStringLiteral("Preset"), QStringLiteral("Wallpaper")}, true)},
        {QStringLiteral("descending"), false},
        {QStringLiteral("ratingtags"), ratings},
        {QStringLiteral("resolutiontags"), tagMap(commonResolutions, true)},
        {QStringLiteral("sort"), QStringLiteral("name")},
        {QStringLiteral("sourcetags"), tagMap({QStringLiteral("Local"), QStringLiteral("Workshop")}, true)},
        {QStringLiteral("tags"), tags},
        {QStringLiteral("type"), QString()},
        {QStringLiteral("typetags"), tagMap({QStringLiteral("Application"), QStringLiteral("Scene"),
                                             QStringLiteral("Video"), QStringLiteral("Web")},
                                            true)},
        {QStringLiteral("utilitytags"), QVariantMap{}},
    };
    if (scope == FilterModel::Scope::Workshop) {
        filters.insert(QStringLiteral("sort"), QStringLiteral("trend_year"));
        QVariantMap workshopTags = filters.value(QStringLiteral("tags")).toMap();
        workshopTags.insert(QStringLiteral("Unspecified"), false);
        filters.insert(QStringLiteral("tags"), workshopTags);
        QVariantMap typeTags = filters.value(QStringLiteral("typetags")).toMap();
        typeTags.insert(QStringLiteral("Application"), false);
        filters.insert(QStringLiteral("typetags"), typeTags);
    }
    return filters;
}

bool isTagMap(const QVariant &value) {
    return value.typeId() == QMetaType::QVariantMap;
}

QVariantMap mergeFilterConfig(const QVariantMap &defaults, const QVariantMap &saved) {
    QVariantMap merged = defaults;
    for (auto it = saved.constBegin(); it != saved.constEnd(); ++it) {
        const QVariant fallback = defaults.value(it.key());
        if (isTagMap(fallback) && isTagMap(it.value())) {
            QVariantMap combined = fallback.toMap();
            for (auto tag = it.value().toMap().constBegin(); tag != it.value().toMap().constEnd(); ++tag) {
                combined.insert(tag.key(), tag.value());
            }
            merged.insert(it.key(), combined);
        } else {
            merged.insert(it.key(), it.value());
        }
    }
    return merged;
}

QStringList lowered(const QStringList &names) {
    QStringList result;
    for (const QString &name : names) {
        result.append(name.toLower());
    }
    return result;
}

QStringList activeNames(const QVariantMap &tags) {
    QStringList names;
    for (auto it = tags.constBegin(); it != tags.constEnd(); ++it) {
        if (it.value().toBool()) {
            names.append(it.key().toLower());
        }
    }
    return names;
}

bool containsAny(const QStringList &haystack, const QStringList &needles) {
    return std::any_of(needles.cbegin(), needles.cend(),
                       [&haystack](const QString &needle) { return haystack.contains(needle); });
}

QString sortKeyName(const WallpaperItem &item) {
    return item.title.toLower();
}

} // namespace

// ============================
// Main logic
// ============================

FilterModel::FilterModel(BackendClient *client, Scope scope, QObject *parent)
    : QSortFilterProxyModel(parent),
      m_client(client),
      m_scope(scope),
      m_getMethod(getMethodFor(scope)),
      m_saveMethod(saveMethodFor(scope)),
      m_defaults(defaultFilters(scope)),
      m_filters(m_defaults),
      m_sortMethod(QLatin1String(kSortDateDesc)) {
    setDynamicSortFilter(true);
    rebuildActiveTags();
    connect(this, &QAbstractItemModel::rowsInserted, this, &FilterModel::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &FilterModel::countChanged);
    connect(this, &QAbstractItemModel::modelReset, this, &FilterModel::countChanged);
    connect(this, &QAbstractItemModel::layoutChanged, this, &FilterModel::countChanged);
}

int FilterModel::count() const {
    return rowCount();
}

QString FilterModel::searchText() const {
    return m_searchText;
}

void FilterModel::setSearchText(const QString &text) {
    if (m_searchText == text) {
        return;
    }
    m_searchText = text;
    invalidate();
    emit searchTextChanged();
}

QString FilterModel::sortMethod() const {
    return m_sortMethod;
}

void FilterModel::setSortMethod(const QString &method) {
    if (m_sortMethod == method) {
        return;
    }
    m_sortMethod = method;
    invalidate();
    emit sortMethodChanged();
}

QVariantMap FilterModel::filters() const {
    return m_filters;
}

QVariantMap FilterModel::defaults() const {
    return m_defaults;
}

void FilterModel::setSourceModel(QAbstractItemModel *model) {
    QSortFilterProxyModel::setSourceModel(model);
    sort(0, Qt::AscendingOrder);
}

void FilterModel::load() {
    QPointer<FilterModel> self(this);
    m_client->call(m_getMethod, {}, [self](QJsonValue result, QString error) {
        if (!self) {
            return;
        }
        if (!error.isEmpty()) {
            qCWarning(lcWallpaper) << self->m_getMethod << "failed:" << error;
            emit self->loaded();
            return;
        }
        const QVariantMap saved = result.toObject().value(QStringLiteral("filters")).toObject().toVariantMap();
        self->setFilters(mergeFilterConfig(self->m_defaults, saved));
        emit self->loaded();
    });
}

void FilterModel::save() {
    m_client->call(m_saveMethod, QJsonObject::fromVariantMap(m_filters),
                   [saveMethod = m_saveMethod](QJsonValue, QString error) {
                       if (!error.isEmpty()) {
                           qCWarning(lcWallpaper) << saveMethod << "failed:" << error;
                       }
                   });
}

void FilterModel::toggleTag(const QString &key, const QString &item) {
    const QVariantMap tags = m_filters.value(key).toMap();
    setTags(key, {item}, !tags.value(item).toBool());
}

void FilterModel::setTags(const QString &key, const QStringList &items, bool state) {
    QVariantMap next = m_filters;
    QVariantMap tags = next.value(key).toMap();
    for (const QString &item : items) {
        tags.insert(item, state);
    }
    next.insert(key, tags);
    setFilters(next);
    save();
}

void FilterModel::reset() {
    setFilters(m_defaults);
    save();
}

void FilterModel::setSubscribedIds(const QStringList &ids) {
    const QSet<QString> next(ids.cbegin(), ids.cend());
    const bool changed = !m_subscribedLoaded || next != m_subscribedIds;
    m_subscribedIds = next;
    m_subscribedLoaded = true;
    if (changed) {
        invalidate();
    }
}

void FilterModel::clearSubscribedIds() {
    if (!m_subscribedLoaded) {
        return;
    }
    m_subscribedIds.clear();
    m_subscribedLoaded = false;
    invalidate();
}

void FilterModel::removeSubscribedId(const QString &id) {
    if (m_subscribedIds.remove(id)) {
        invalidate();
    }
}

void FilterModel::setFilters(const QVariantMap &filters) {
    m_filters = filters;
    rebuildActiveTags();
    invalidate();
    emit filtersChanged();
}

void FilterModel::rebuildActiveTags() {
    m_activeTags.clear();
    for (const QString &category : kCategories) {
        const QStringList names = activeNames(m_filters.value(category).toMap());
        if (!names.isEmpty()) {
            m_activeTags.insert(category, names);
        }
    }
}

bool FilterModel::filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const {
    Q_UNUSED(sourceParent);
    const WallpaperItem *item = itemFor(sourceModel()->index(sourceRow, 0));
    if (!item) {
        return false;
    }
    if (m_scope == Scope::Installed && item->isWorkshop && m_subscribedLoaded &&
        !m_subscribedIds.contains(item->workshopId)) {
        return false;
    }
    return matchesSearch(*item) && matchesFilters(*item);
}

bool FilterModel::lessThan(const QModelIndex &left, const QModelIndex &right) const {
    const WallpaperItem *a = itemFor(left);
    const WallpaperItem *b = itemFor(right);
    if (!a || !b) {
        return false;
    }
    const bool descending =
        m_sortMethod == QLatin1String(kSortDateDesc) || m_sortMethod == QLatin1String(kSortNameDesc);
    if (m_sortMethod.startsWith(QLatin1String("date"))) {
        if (a->installDate != b->installDate) {
            return descending ? a->installDate > b->installDate : a->installDate < b->installDate;
        }
        return sortKeyName(*a) < sortKeyName(*b);
    }
    const QString nameA = sortKeyName(*a);
    const QString nameB = sortKeyName(*b);
    return descending ? nameA > nameB : nameA < nameB;
}

const WallpaperItem *FilterModel::itemFor(const QModelIndex &sourceIndex) const {
    const auto *model = qobject_cast<WallpaperModel *>(sourceModel());
    return model ? model->itemAt(sourceIndex.row()) : nullptr;
}

bool FilterModel::matchesSearch(const WallpaperItem &item) const {
    const QString query = m_searchText.trimmed().toLower();
    if (query.isEmpty()) {
        return true;
    }
    return item.title.toLower().contains(query) || item.id.toLower().contains(query);
}

bool FilterModel::matchesFilters(const WallpaperItem &item) const {
    if (m_activeTags.isEmpty()) {
        return true;
    }
    const QStringList wallpaperTags = lowered(item.tags);
    const QString rating = item.contentRating.isEmpty() ? QLatin1String(kEveryone) : item.contentRating;
    const QStringList genreTags = wallpaperTags.isEmpty() ? QStringList{QLatin1String(kUnspecifiedTag)} : wallpaperTags;

    for (auto it = m_activeTags.constBegin(); it != m_activeTags.constEnd(); ++it) {
        const QStringList &tags = it.value();
        const QString &category = it.key();
        bool ok = true;
        if (category == QLatin1String("typetags")) {
            ok = tags.contains(item.type);
        } else if (category == QLatin1String("ratingtags")) {
            ok = tags.contains(rating);
        } else if (category == QLatin1String("sourcetags")) {
            const bool allowed =
                item.isWorkshop ? tags.contains(QLatin1String(kWorkshopTag)) : tags.contains(QLatin1String(kLocalTag));
            ok = allowed;
        } else if (category == QLatin1String("utilitytags")) {
            const bool needsApproved = tags.contains(QLatin1String(kApprovedTag));
            ok = !needsApproved || item.approved;
            QStringList others;
            for (const QString &tag : tags) {
                if (tag != QLatin1String(kApprovedTag)) {
                    others.append(tag);
                }
            }
            ok = ok && (others.isEmpty() || containsAny(wallpaperTags, others));
        } else if (category == QLatin1String("categorytags")) {
            ok = tags.contains(QLatin1String(kWallpaperTag)) || containsAny(wallpaperTags, tags);
        } else if (category == QLatin1String("resolutiontags")) {
            ok = true;
        } else {
            ok = containsAny(genreTags, tags);
        }
        if (!ok) {
            return false;
        }
    }
    return true;
}
