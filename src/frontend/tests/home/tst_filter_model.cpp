#include "fake_backend.h"
#include "filter_model.h"
#include "wallpaper_model.h"

#include <QJsonArray>
#include <QSignalSpy>

#include <memory>
#include "../test_main.h"

// ============================
// Helpers
// ============================

namespace {

QJsonObject wallpaperEntry(const QString &title, const QString &type, const QJsonArray &tags, const QString &rating,
                           qint64 installDate, bool approved = false) {
    QJsonObject project{
        {QStringLiteral("title"), title},       {QStringLiteral("type"), type},
        {QStringLiteral("tags"), tags},         {QStringLiteral("contentrating"), rating},
        {QStringLiteral("approved"), approved},
    };
    return QJsonObject{
        {QStringLiteral("projectData"), project},
        {QStringLiteral("installDate"), static_cast<double>(installDate)},
    };
}

QJsonObject sampleWallpapers() {
    return QJsonObject{
        {QStringLiteral("alpha-local"),
         wallpaperEntry(QStringLiteral("Alpha"), QStringLiteral("Scene"), QJsonArray{QStringLiteral("Nature")},
                        QStringLiteral("Everyone"), 100, true)},
        {QStringLiteral("2001"), wallpaperEntry(QStringLiteral("Beta"), QStringLiteral("Video"),
                                                QJsonArray{QStringLiteral("Anime")}, QStringLiteral("Mature"), 300)},
        {QStringLiteral("gamma"),
         wallpaperEntry(QStringLiteral("Gamma"), QStringLiteral("Scene"), QJsonArray{}, QString(), 200)},
        {QStringLiteral("delta"),
         wallpaperEntry(QStringLiteral("Delta"), QStringLiteral("Scene"), QJsonArray{QStringLiteral("Unknown")},
                        QStringLiteral("Everyone"), 400)},
    };
}

QStringList titlesOf(const FilterModel &model) {
    QStringList titles;
    for (int row = 0; row < model.rowCount(); ++row) {
        titles.append(model.data(model.index(row, 0), WallpaperModel::TitleRole).toString());
    }
    return titles;
}

struct Fixture {
    FakeBackend backend;
    std::unique_ptr<WallpaperModel> wallpapers;
    std::unique_ptr<FilterModel> filters;
    std::unique_ptr<FilterModel> workshopFilters;

    bool load() {
        if (!backend.start()) {
            return false;
        }
        wallpapers = std::make_unique<WallpaperModel>(&backend.client());
        filters = std::make_unique<FilterModel>(&backend.client());
        filters->setSourceModel(wallpapers.get());
        workshopFilters = std::make_unique<FilterModel>(&backend.client(), FilterModel::Scope::Workshop);
        workshopFilters->setSourceModel(wallpapers.get());
        wallpapers->reload();
        backend.replyWallpapers(backend.nextRequest(), sampleWallpapers());
        return QTest::qWaitFor([this] { return wallpapers->count() == 4; }, fake_backend::kWaitMs);
    }
};

} // namespace

// ============================
// Tests
// ============================

class TstFilterModel : public QObject {
    Q_OBJECT

  private slots:
    void defaultsHideItemsOutsideEnabledTags();
    void searchMatchesTitleAndFolder();
    void sortsByNameAndDate();
    void toggleTagChangesVisibleRows();
    void resetRestoresDefaults();
    void loadMergesSavedTagsOverDefaults();
    void saveSendsFilterObject();
    void loadMergesWorkshopFiltersOverWorkshopDefaults();
    void workshopToggleSavesWorkshopFilters();
    void workshopItemShownBeforeSubscribedIdsLoaded();
    void workshopItemShownWhenSubscribed();
    void workshopItemHiddenWhenNotSubscribed();
    void removeSubscribedIdHidesWorkshopItem();
    void localItemsIgnoreSubscribedIds();
    void workshopScopeIgnoresSubscribedIds();
};

void TstFilterModel::defaultsHideItemsOutsideEnabledTags() {
    Fixture fixture;
    QVERIFY(fixture.load());
    QCOMPARE(titlesOf(*fixture.filters), (QStringList{QStringLiteral("Gamma"), QStringLiteral("Alpha")}));
}

void TstFilterModel::searchMatchesTitleAndFolder() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->setSearchText(QStringLiteral("  ALPHA "));
    QCOMPARE(titlesOf(*fixture.filters), (QStringList{QStringLiteral("Alpha")}));

    fixture.filters->setSearchText(QStringLiteral("2001"));
    fixture.filters->toggleTag(QStringLiteral("ratingtags"), QStringLiteral("Mature"));
    QCOMPARE(titlesOf(*fixture.filters), (QStringList{QStringLiteral("Beta")}));
}

void TstFilterModel::sortsByNameAndDate() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->setTags(QStringLiteral("ratingtags"), {QStringLiteral("Mature")}, true);
    fixture.filters->setTags(QStringLiteral("tags"), {QStringLiteral("Unknown")}, true);

    fixture.filters->setSortMethod(QStringLiteral("date-desc"));
    QCOMPARE(titlesOf(*fixture.filters), (QStringList{QStringLiteral("Delta"), QStringLiteral("Beta"),
                                                      QStringLiteral("Gamma"), QStringLiteral("Alpha")}));

    fixture.filters->setSortMethod(QStringLiteral("date-asc"));
    QCOMPARE(titlesOf(*fixture.filters), (QStringList{QStringLiteral("Alpha"), QStringLiteral("Gamma"),
                                                      QStringLiteral("Beta"), QStringLiteral("Delta")}));

    fixture.filters->setSortMethod(QStringLiteral("name-asc"));
    QCOMPARE(titlesOf(*fixture.filters), (QStringList{QStringLiteral("Alpha"), QStringLiteral("Beta"),
                                                      QStringLiteral("Delta"), QStringLiteral("Gamma")}));

    fixture.filters->setSortMethod(QStringLiteral("name-desc"));
    QCOMPARE(titlesOf(*fixture.filters), (QStringList{QStringLiteral("Gamma"), QStringLiteral("Delta"),
                                                      QStringLiteral("Beta"), QStringLiteral("Alpha")}));
}

void TstFilterModel::toggleTagChangesVisibleRows() {
    Fixture fixture;
    QVERIFY(fixture.load());
    QSignalSpy changed(fixture.filters.get(), &FilterModel::filtersChanged);

    fixture.filters->toggleTag(QStringLiteral("tags"), QStringLiteral("Nature"));
    QCOMPARE(fixture.filters->filters().value(QStringLiteral("tags")).toMap().value(QStringLiteral("Nature")).toBool(),
             false);
    QCOMPARE(titlesOf(*fixture.filters), (QStringList{QStringLiteral("Gamma")}));
    QCOMPARE(changed.count(), 1);
}

void TstFilterModel::resetRestoresDefaults() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->toggleTag(QStringLiteral("typetags"), QStringLiteral("Scene"));
    QVERIFY(fixture.filters->filters() != fixture.filters->defaults());

    fixture.filters->reset();
    QCOMPARE(fixture.filters->filters(), fixture.filters->defaults());
}

void TstFilterModel::loadMergesSavedTagsOverDefaults() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->load();
    const QJsonObject request = fixture.backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("get-installed-filters"));
    fixture.backend.reply(
        request,
        QJsonObject{{QStringLiteral("success"), true},
                    {QStringLiteral("filters"),
                     QJsonObject{{QStringLiteral("ratingtags"), QJsonObject{{QStringLiteral("Mature"), true}}}}}});
    QVERIFY(QTest::qWaitFor(
        [&] {
            return fixture.filters->filters()
                .value(QStringLiteral("ratingtags"))
                .toMap()
                .value(QStringLiteral("Mature"))
                .toBool();
        },
        fake_backend::kWaitMs));

    const QVariantMap ratings = fixture.filters->filters().value(QStringLiteral("ratingtags")).toMap();
    QVERIFY(ratings.value(QStringLiteral("Everyone")).toBool());
}

void TstFilterModel::saveSendsFilterObject() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->setTags(QStringLiteral("sourcetags"), {QStringLiteral("Local")}, false);

    const QJsonObject request = fixture.backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("save-installed-filters"));
    const QJsonObject sent = request.value(QStringLiteral("params")).toObject();
    QCOMPARE(sent.value(QStringLiteral("sourcetags")).toObject().value(QStringLiteral("Local")).toBool(), false);
}

void TstFilterModel::loadMergesWorkshopFiltersOverWorkshopDefaults() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.workshopFilters->load();
    const QJsonObject request = fixture.backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("get-workshop-filters"));
    const QJsonObject ratingTags{{QStringLiteral("Mature"), true}};
    const QJsonObject typeTags{{QStringLiteral("Application"), true}};
    const QJsonObject savedFilters{{QStringLiteral("ratingtags"), ratingTags}, {QStringLiteral("typetags"), typeTags}};
    fixture.backend.reply(request,
                          QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("filters"), savedFilters}});
    QVERIFY(QTest::qWaitFor(
        [&] {
            return fixture.workshopFilters->filters()
                .value(QStringLiteral("ratingtags"))
                .toMap()
                .value(QStringLiteral("Mature"))
                .toBool();
        },
        fake_backend::kWaitMs));

    QVERIFY(fixture.workshopFilters->filters()
                .value(QStringLiteral("typetags"))
                .toMap()
                .value(QStringLiteral("Application"))
                .toBool());
    QCOMPARE(fixture.workshopFilters->filters().value(QStringLiteral("sort")).toString(), QStringLiteral("trend_year"));
    QCOMPARE(fixture.workshopFilters->defaults()
                 .value(QStringLiteral("tags"))
                 .toMap()
                 .value(QStringLiteral("Unspecified"))
                 .toBool(),
             false);
    QCOMPARE(fixture.workshopFilters->defaults()
                 .value(QStringLiteral("typetags"))
                 .toMap()
                 .value(QStringLiteral("Application"))
                 .toBool(),
             false);
    QCOMPARE(
        fixture.filters->filters().value(QStringLiteral("ratingtags")).toMap().value(QStringLiteral("Mature")).toBool(),
        false);
}

void TstFilterModel::workshopToggleSavesWorkshopFilters() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.workshopFilters->toggleTag(QStringLiteral("tags"), QStringLiteral("Nature"));

    const QJsonObject request = fixture.backend.nextRequest();
    QCOMPARE(request.value(QStringLiteral("method")).toString(), QStringLiteral("save-workshop-filters"));
    const QJsonObject sent = request.value(QStringLiteral("params")).toObject();
    QCOMPARE(sent.value(QStringLiteral("tags")).toObject().value(QStringLiteral("Nature")).toBool(), false);
    QCOMPARE(sent.value(QStringLiteral("sort")).toString(), QStringLiteral("trend_year"));
    QCOMPARE(sent.value(QStringLiteral("typetags")).toObject().value(QStringLiteral("Application")).toBool(), false);
    QVERIFY(fixture.filters->filters().value(QStringLiteral("tags")).toMap().value(QStringLiteral("Nature")).toBool());
}

void TstFilterModel::workshopItemShownBeforeSubscribedIdsLoaded() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->setTags(QStringLiteral("ratingtags"), {QStringLiteral("Mature")}, true);
    QVERIFY(titlesOf(*fixture.filters).contains(QStringLiteral("Beta")));
}

void TstFilterModel::workshopItemShownWhenSubscribed() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->setTags(QStringLiteral("ratingtags"), {QStringLiteral("Mature")}, true);
    fixture.filters->setSubscribedIds({QStringLiteral("2001")});
    QVERIFY(titlesOf(*fixture.filters).contains(QStringLiteral("Beta")));
}

void TstFilterModel::workshopItemHiddenWhenNotSubscribed() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->setTags(QStringLiteral("ratingtags"), {QStringLiteral("Mature")}, true);
    fixture.filters->setSubscribedIds({QStringLiteral("999")});
    QVERIFY(!titlesOf(*fixture.filters).contains(QStringLiteral("Beta")));
}

void TstFilterModel::removeSubscribedIdHidesWorkshopItem() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->setTags(QStringLiteral("ratingtags"), {QStringLiteral("Mature")}, true);
    fixture.filters->setSubscribedIds({QStringLiteral("2001")});
    QVERIFY(titlesOf(*fixture.filters).contains(QStringLiteral("Beta")));

    fixture.filters->removeSubscribedId(QStringLiteral("2001"));
    QVERIFY(!titlesOf(*fixture.filters).contains(QStringLiteral("Beta")));
}

void TstFilterModel::localItemsIgnoreSubscribedIds() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.filters->setSubscribedIds({});
    const QStringList titles = titlesOf(*fixture.filters);
    QVERIFY(titles.contains(QStringLiteral("Alpha")));
    QVERIFY(titles.contains(QStringLiteral("Gamma")));
}

void TstFilterModel::workshopScopeIgnoresSubscribedIds() {
    Fixture fixture;
    QVERIFY(fixture.load());
    fixture.workshopFilters->setTags(QStringLiteral("ratingtags"), {QStringLiteral("Mature")}, true);
    fixture.workshopFilters->setTags(QStringLiteral("typetags"), {QStringLiteral("Video")}, true);
    const QStringList before = titlesOf(*fixture.workshopFilters);
    QVERIFY(before.contains(QStringLiteral("Beta")));

    fixture.workshopFilters->setSubscribedIds({QStringLiteral("999")});
    QCOMPARE(titlesOf(*fixture.workshopFilters), before);
}

LWPE_GUI_REGISTER_TEST(TstFilterModel)
#include "tst_filter_model.moc"
