#include "SteamHomeLookup.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QTest>
#include "../test_main.h"

using namespace lwpe_gui::steam;

namespace {

const char *const kNativeClient = ".steam/sdk64/steamclient.so";
const char *const kNativePid = ".steam/steam.pid";
const char *const kFlatpakHome = ".var/app/com.valvesoftware.Steam";
const char *const kFlatpakClient = ".var/app/com.valvesoftware.Steam/.steam/sdk64/steamclient.so";
const qint64 kRunningPid = 4242;

void writeFile(const QString &path, const QString &text = QString()) {
    QVERIFY(QDir().mkpath(QFileInfo(path).absolutePath()));
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly));
    file.write(text.toUtf8());
}

QString pathIn(const QString &dir, const char *relative) {
    return QDir(dir).filePath(QString::fromLatin1(relative));
}

bool nothingRunning(qint64) { return false; }

bool onlyRunningPidIsRunning(qint64 pid) { return pid == kRunningPid; }

} // namespace

class TstSteamHome : public QObject {
    Q_OBJECT

  private slots:
    void nothingInstalledReturnsHome() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString home = tmp.path();

        QCOMPARE(findSteamHome(home, nothingRunning), home);
    }

    void onlyNativeNotRunningReturnsHome() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString home = tmp.path();
        writeFile(pathIn(home, kNativeClient));

        QCOMPARE(findSteamHome(home, nothingRunning), home);
    }

    void onlyFlatpakReturnsFlatpakFolder() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString home = tmp.path();
        writeFile(pathIn(home, kFlatpakClient));

        QCOMPARE(findSteamHome(home, nothingRunning), pathIn(home, kFlatpakHome));
    }

    void bothNativeRunningReturnsHome() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString home = tmp.path();
        writeFile(pathIn(home, kNativeClient));
        writeFile(pathIn(home, kNativePid), QString::number(kRunningPid));
        writeFile(pathIn(home, kFlatpakClient));

        QCOMPARE(findSteamHome(home, onlyRunningPidIsRunning), home);
    }

    void bothNativeNotRunningReturnsFlatpakFolder() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString home = tmp.path();
        writeFile(pathIn(home, kNativeClient));
        writeFile(pathIn(home, kNativePid), QString::number(kRunningPid));
        writeFile(pathIn(home, kFlatpakClient));

        QCOMPARE(findSteamHome(home, nothingRunning), pathIn(home, kFlatpakHome));
    }

    void bothPidFileUnreadableReturnsFlatpakFolder() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const QString home = tmp.path();
        writeFile(pathIn(home, kNativeClient));
        writeFile(pathIn(home, kFlatpakClient));

        writeFile(pathIn(home, kNativePid), QString());
        QCOMPARE(findSteamHome(home, onlyRunningPidIsRunning), pathIn(home, kFlatpakHome));

        writeFile(pathIn(home, kNativePid), QStringLiteral("abc"));
        QCOMPARE(findSteamHome(home, onlyRunningPidIsRunning), pathIn(home, kFlatpakHome));
    }
};

LWPE_GUI_REGISTER_TEST(TstSteamHome)
#include "tst_steam_home.moc"
