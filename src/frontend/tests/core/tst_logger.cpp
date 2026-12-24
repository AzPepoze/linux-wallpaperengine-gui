#include "logger.h"

#include <QColor>
#include <QRegularExpression>
#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const QTime kTime(12, 34, 56, 789);
const QString kCategory = QStringLiteral("lwpe_gui.backend");
constexpr quint32 kEmptyHash = 0x811c9dc5u;
constexpr quint32 kHashOfA = 0xe40c292cu;
constexpr quint32 kHashOfFoobar = 0xbf9cf968u;
constexpr int kHueDegrees = 360;
constexpr double kHueTolerance = 0.01;
constexpr double kSaturationTarget = 0.45;
constexpr double kLightnessTarget = 0.75;
constexpr double kColorTolerance = 0.02;

} // namespace

// ============================
// Helpers
// ============================

namespace {

QColor colorFromPrefix(const QString &prefix) {
    static const QRegularExpression pattern(QStringLiteral("\\x1b\\[38;2;(\\d+);(\\d+);(\\d+)m"));
    const QRegularExpressionMatch match = pattern.match(prefix);
    return QColor(match.captured(1).toInt(), match.captured(2).toInt(), match.captured(3).toInt());
}

} // namespace

// ============================
// Tests
// ============================

class TstLogger : public QObject {
    Q_OBJECT

  private slots:
    void fnvMatchesReferenceVectors();
    void plainLineHasTimeLevelAndCategory();
    void colorLineWrapsCategoryInAnsi();
    void categoryColorIsPastelFromHash();
    void shortCategoryStripsPrefix();
    void categoryColorIsDeterministic();
};

void TstLogger::fnvMatchesReferenceVectors() {
    QCOMPARE(Logger::fnv1a32(QString()), kEmptyHash);
    QCOMPARE(Logger::fnv1a32(QStringLiteral("a")), kHashOfA);
    QCOMPARE(Logger::fnv1a32(QStringLiteral("foobar")), kHashOfFoobar);
}

void TstLogger::plainLineHasTimeLevelAndCategory() {
    const QString line = Logger::formatLine(QtWarningMsg, kCategory, QStringLiteral("hello"), kTime, false);
    QCOMPARE(line, QStringLiteral("12:34:56.789 WARN [lwpe_gui.backend] hello"));
}

void TstLogger::colorLineWrapsCategoryInAnsi() {
    const QString prefix = Logger::categoryAnsiPrefix(kCategory);
    const QString line = Logger::formatLine(QtInfoMsg, kCategory, QStringLiteral("hi"), kTime, true);
    QVERIFY(line.startsWith(QStringLiteral("12:34:56.789 INFO ")));
    QVERIFY(line.contains(prefix + QStringLiteral("[lwpe_gui.backend]\x1b[0m hi")));
}

void TstLogger::categoryColorIsPastelFromHash() {
    const QColor color = colorFromPrefix(Logger::categoryAnsiPrefix(kCategory));
    const double expectedHue = static_cast<double>(Logger::fnv1a32(kCategory) % kHueDegrees) / kHueDegrees;
    QVERIFY(qAbs(color.hueF() - expectedHue) < kHueTolerance);
    QVERIFY(qAbs(color.hslSaturationF() - kSaturationTarget) < kColorTolerance);
    QVERIFY(qAbs(color.lightnessF() - kLightnessTarget) < kColorTolerance);
    QCOMPARE(Logger::categoryColor(kCategory).rgb(), color.rgb());
}

void TstLogger::shortCategoryStripsPrefix() {
    QCOMPARE(Logger::shortCategory(QStringLiteral("lwpe_gui.backend")), QStringLiteral("Backend"));
    QCOMPARE(Logger::shortCategory(QStringLiteral("lwpe_gui.steam")), QStringLiteral("Steam"));
    QCOMPARE(Logger::shortCategory(QStringLiteral("backend")), QStringLiteral("Backend"));
    QCOMPARE(Logger::shortCategory(QStringLiteral("default")), QStringLiteral("Default"));
    QVERIFY(Logger::shortCategory(QString()).isEmpty());
}

void TstLogger::categoryColorIsDeterministic() {
    const QColor first = Logger::categoryColor(QStringLiteral("Backend"));
    const QColor again = Logger::categoryColor(QStringLiteral("Backend"));
    const QColor other = Logger::categoryColor(QStringLiteral("Frontend"));
    QCOMPARE(first, again);
    QVERIFY(first != other);
}

LWPE_GUI_REGISTER_TEST(TstLogger)
#include "tst_logger.moc"
