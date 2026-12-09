#include "workshop_model.h"

#include <QSignalSpy>
#include <QTest>
#include <QVariantMap>
#include "../test_main.h"

// ============================
// Helpers
// ============================

namespace {

QVariantMap rawItem(const QString &id, const QString &title = QStringLiteral("Title")) {
    return QVariantMap {
        { "publishedfileid", id },
        { "result", 1 },
        { "title", title },
        { "preview_url", QStringLiteral("https://example.invalid/%1.jpg").arg(id) },
        { "tags", QStringList { QStringLiteral("Scenery"), QStringLiteral("Approved") } },
        { "subscriptions", 12 },
        { "views", 34 },
    };
}

QVariantList rawItems(int count, int firstId = 1) {
    QVariantList list;
    for (int i = 0; i < count; ++i) {
        list.append(rawItem(QString::number(firstId + i)));
    }
    return list;
}

} // namespace

// ============================
// Tests
// ============================

class TstWorkshopModel : public QObject {
    Q_OBJECT

  private slots:
    void pageCountAndHasMoreFollowItemsPerPage();
    void hasMoreIsFalseOnTheLastPage();
    void appendAddsRowsAfterTheExistingOnes();
    void replaceResetsRows();
    void invalidItemsAreSkipped();
    void tagObjectsAndStringsAreBothAccepted();
    void previewFallsBackToImage();
    void clearEmptiesTheModel();
    void changingPageSizeEmitsPaging();
};

void TstWorkshopModel::pageCountAndHasMoreFollowItemsPerPage() {
    WorkshopModel model;
    model.setItemsPerPage(50);
    model.setPage(1);
    model.setResults(rawItems(50), 120, false);

    QCOMPARE(model.count(), 50);
    QCOMPARE(model.totalItems(), 120);
    QCOMPARE(model.pageCount(), 3);
    QVERIFY(model.hasMore());
}

void TstWorkshopModel::hasMoreIsFalseOnTheLastPage() {
    WorkshopModel model;
    model.setItemsPerPage(50);
    model.setPage(3);
    model.setResults(rawItems(20, 101), 120, true);

    QCOMPARE(model.count(), 20);
    QVERIFY(!model.hasMore());
    QCOMPARE(model.pageCount(), 3);
}

void TstWorkshopModel::appendAddsRowsAfterTheExistingOnes() {
    WorkshopModel model;
    model.setItemsPerPage(50);
    model.setPage(1);
    model.setResults(rawItems(2), 4, false);
    QSignalSpy inserted(&model, &QAbstractItemModel::rowsInserted);

    model.setPage(2);
    model.setResults(rawItems(2, 3), 4, true);

    QCOMPARE(model.count(), 4);
    QCOMPARE(inserted.count(), 1);
    QCOMPARE(model.index(2, 0).data(WorkshopModel::FileIdRole).toString(), QStringLiteral("3"));
}

void TstWorkshopModel::replaceResetsRows() {
    WorkshopModel model;
    model.setResults(rawItems(3), 3, false);
    QSignalSpy resets(&model, &QAbstractItemModel::modelReset);

    model.setResults(rawItems(1, 9), 1, false);

    QCOMPARE(resets.count(), 1);
    QCOMPARE(model.count(), 1);
    QCOMPARE(model.index(0, 0).data(WorkshopModel::FileIdRole).toString(), QStringLiteral("9"));
}

void TstWorkshopModel::invalidItemsAreSkipped() {
    WorkshopModel model;
    QVariantMap failed = rawItem(QStringLiteral("5"));
    failed.insert(QStringLiteral("result"), 9);
    QVariantMap untitled = rawItem(QStringLiteral("6"), QString());
    QVariantMap noId = rawItem(QString());

    model.setResults(QVariantList { rawItem(QStringLiteral("4")), failed, untitled, noId }, 4, false);

    QCOMPARE(model.count(), 1);
    QCOMPARE(model.index(0, 0).data(WorkshopModel::FileIdRole).toString(), QStringLiteral("4"));
}

void TstWorkshopModel::tagObjectsAndStringsAreBothAccepted() {
    WorkshopModel model;
    QVariantMap withObjects = rawItem(QStringLiteral("7"));
    withObjects.insert(QStringLiteral("tags"),
                       QVariantList { QVariantMap { { "tag", "Anime" }, { "display_name", "Anime" } },
                                      QVariantMap { { "tag", "Nature" }, { "display_name", "Nature" } } });

    model.setResults(QVariantList { withObjects }, 1, false);

    QCOMPARE(model.index(0, 0).data(WorkshopModel::TagsRole).toStringList(),
             (QStringList { QStringLiteral("Anime"), QStringLiteral("Nature") }));
    QVERIFY(!model.index(0, 0).data(WorkshopModel::ApprovedRole).toBool());
}

void TstWorkshopModel::previewFallsBackToImage() {
    WorkshopModel model;
    QVariantMap raw = rawItem(QStringLiteral("8"));
    raw.insert(QStringLiteral("preview_url"), QString());
    raw.insert(QStringLiteral("image"), QStringLiteral("https://example.invalid/image.jpg"));

    model.setResults(QVariantList { raw }, 1, false);

    QCOMPARE(model.index(0, 0).data(WorkshopModel::PreviewRole).toString(),
             QStringLiteral("https://example.invalid/image.jpg"));
    QVERIFY(model.index(0, 0).data(WorkshopModel::ApprovedRole).toBool());
}

void TstWorkshopModel::clearEmptiesTheModel() {
    WorkshopModel model;
    model.setResults(rawItems(4), 4, false);

    model.clear();

    QCOMPARE(model.count(), 0);
    QCOMPARE(model.totalItems(), 0);
    QCOMPARE(model.pageCount(), 1);
}

void TstWorkshopModel::changingPageSizeEmitsPaging() {
    WorkshopModel model;
    QSignalSpy paging(&model, &WorkshopModel::pagingChanged);

    model.setItemsPerPage(100);
    model.setItemsPerPage(100);

    QCOMPARE(model.itemsPerPage(), 100);
    QCOMPARE(paging.count(), 1);
}

WPE_REGISTER_TEST(TstWorkshopModel)
#include "tst_workshop_model.moc"
