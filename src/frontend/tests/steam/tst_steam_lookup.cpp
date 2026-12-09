#include "SteamLibraryLookup.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QTest>
#include "../test_main.h"

using namespace wpe::steam;

namespace {

    const char* const kLibraryRelative = "build/third_party/steamworks/linux64/libsteam_api.so";
    const char* const kLibraryName = "libsteam_api.so";

    void makeDirs(const QString& path)
    {
        QVERIFY(QDir().mkpath(path));
    }

    void touchFile(const QString& path)
    {
        makeDirs(QFileInfo(path).absolutePath());
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
    }

    QString devLibraryIn(const QString& treeRoot)
    {
        return QFileInfo(QDir(treeRoot).filePath(QString::fromLatin1(kLibraryRelative))).absoluteFilePath();
    }

} // namespace

class TstSteamLookup : public QObject
{
    Q_OBJECT

private slots:
    void foundInCwd()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString project = tmp.path() + QStringLiteral("/project");
        const QString expected = devLibraryIn(project);
        touchFile(expected);

        QCOMPARE(findSteamLibrary(QString(), project, QString()), expected);
    }

    void foundInParentOfCwd()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString project = tmp.path() + QStringLiteral("/project");
        const QString expected = devLibraryIn(project);
        touchFile(expected);
        const QString cwd = project + QStringLiteral("/src/nested");
        makeDirs(cwd);

        QCOMPARE(findSteamLibrary(QString(), cwd, QString()), expected);
    }

    void cwdWinsOverAppDir()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString cwdTree = tmp.path() + QStringLiteral("/cwd");
        const QString appTree = tmp.path() + QStringLiteral("/app");
        const QString expected = devLibraryIn(cwdTree);
        touchFile(expected);
        touchFile(devLibraryIn(appTree));
        const QString appDir = appTree + QStringLiteral("/bin");
        makeDirs(appDir);

        QCOMPARE(findSteamLibrary(appDir, cwdTree, QString()), expected);
    }

    void foundInAppDirParent()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString appTree = tmp.path() + QStringLiteral("/app");
        const QString expected = devLibraryIn(appTree);
        touchFile(expected);
        const QString appDir = appTree + QStringLiteral("/bin");
        makeDirs(appDir);
        const QString cwd = tmp.path() + QStringLiteral("/elsewhere");
        makeDirs(cwd);

        QCOMPARE(findSteamLibrary(appDir, cwd, QString()), expected);
    }

    void foundViaEnvDir()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString envDir = tmp.path() + QStringLiteral("/env");
        const QString expected = QFileInfo(QDir(envDir).filePath(QString::fromLatin1(kLibraryName))).absoluteFilePath();
        touchFile(expected);
        const QString cwd = tmp.path() + QStringLiteral("/empty");
        makeDirs(cwd);

        QCOMPARE(findSteamLibrary(QString(), cwd, envDir), expected);
    }

    void foundViaEnvFile()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString expected = QFileInfo(tmp.path() + QStringLiteral("/custom-steam.so")).absoluteFilePath();
        touchFile(expected);
        const QString cwd = tmp.path() + QStringLiteral("/empty");
        makeDirs(cwd);

        QCOMPARE(findSteamLibrary(QString(), cwd, expected), expected);
    }

    void missingReturnsEmpty()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString cwd = tmp.path() + QStringLiteral("/a/b");
        makeDirs(cwd);
        const QString appDir = tmp.path() + QStringLiteral("/app/bin");
        makeDirs(appDir);
        const QString envMissing = tmp.path() + QStringLiteral("/no-such-file.so");

        QVERIFY(findSteamLibrary(appDir, cwd, envMissing).isEmpty());
    }
};

WPE_REGISTER_TEST(TstSteamLookup)
#include "tst_steam_lookup.moc"
