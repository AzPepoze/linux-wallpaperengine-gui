#include "desktop_actions.h"

#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const QString kChildName = QStringLiteral("child");
const QString kFileName = QStringLiteral("wallpaper.txt");
const QString kMissingName = QStringLiteral("missing");

} // namespace

// ============================
// Helpers
// ============================

namespace {

// Real folders and a file under a temp home; the test passes this as home.
struct Layout {
    QTemporaryDir home;
    QString folder;
    QString file;

    bool build() {
        if (!home.isValid()) {
            return false;
        }
        folder = QDir(home.path()).filePath(kChildName);
        file = QDir(folder).filePath(kFileName);
        return QDir().mkpath(folder) && QFile(file).open(QIODevice::WriteOnly);
    }
};

} // namespace

// ============================
// Tests
// ============================

class TstDesktopActions : public QObject {
    Q_OBJECT

  private slots:
    void existingFolderIsKept();
    void fileGivesItsFolder();
    void missingChildGivesNearestFolder();
    void tildePathResolvesUnderHome();
    void relativePathResolvesUnderHome();
    void emptyPathGivesNothing();
};

void TstDesktopActions::existingFolderIsKept() {
    Layout layout;
    QVERIFY(layout.build());
    QCOMPARE(nearestExistingFolder(layout.folder, layout.home.path()), layout.folder);
}

void TstDesktopActions::fileGivesItsFolder() {
    Layout layout;
    QVERIFY(layout.build());
    QCOMPARE(nearestExistingFolder(layout.file, layout.home.path()), layout.folder);
}

void TstDesktopActions::missingChildGivesNearestFolder() {
    Layout layout;
    QVERIFY(layout.build());
    const QString missing = QDir(layout.folder).filePath(kMissingName);
    QCOMPARE(nearestExistingFolder(missing, layout.home.path()), layout.folder);
}

void TstDesktopActions::tildePathResolvesUnderHome() {
    Layout layout;
    QVERIFY(layout.build());
    const QString tilde = QStringLiteral("~/") + kChildName;
    QCOMPARE(nearestExistingFolder(tilde, layout.home.path()), layout.folder);
    QCOMPARE(resolveUserPath(tilde, layout.home.path()), layout.folder);
}

void TstDesktopActions::relativePathResolvesUnderHome() {
    Layout layout;
    QVERIFY(layout.build());
    QCOMPARE(nearestExistingFolder(kChildName, layout.home.path()), layout.folder);
}

void TstDesktopActions::emptyPathGivesNothing() {
    Layout layout;
    QVERIFY(layout.build());
    QVERIFY(nearestExistingFolder(QString(), layout.home.path()).isEmpty());
    QVERIFY(resolveUserPath(QString(), layout.home.path()).isEmpty());
}

LWPE_GUI_REGISTER_TEST(TstDesktopActions)
#include "tst_desktop_actions.moc"
