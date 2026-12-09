#include "theme_engine.h"

#include <QColor>
#include <QImage>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const QColor kSource(255, 0, 0);
constexpr int kImageSide = 64;
constexpr double kHalfAlpha = 0.5;
constexpr double kColorTolerance = 0.005;
const QString kBackgroundToken = QStringLiteral("--bg-app");
const QString kTextInverseToken = QStringLiteral("--text-inverse");
const QString kRawRgbToken = QStringLiteral("--primary-raw-rgb");

} // namespace

// ============================
// Helpers
// ============================

namespace {

QUrl writeSolidImage(const QString &path) {
    QImage image(kImageSide, kImageSide, QImage::Format_RGB32);
    image.fill(kSource);
    image.save(path, "PNG");
    return QUrl::fromLocalFile(path);
}

QColor tokenColor(const QVariantMap &tokens, const QString &name) {
    return tokens.value(name).value<QColor>();
}

void compareColor(const QColor &actual, const QColor &expected) {
    QVERIFY(actual.isValid());
    QVERIFY(qAbs(actual.redF() - expected.redF()) < kColorTolerance);
    QVERIFY(qAbs(actual.greenF() - expected.greenF()) < kColorTolerance);
    QVERIFY(qAbs(actual.blueF() - expected.blueF()) < kColorTolerance);
    QVERIFY(qAbs(actual.alphaF() - expected.alphaF()) < kColorTolerance);
}

} // namespace

// ============================
// Tests
// ============================

class TstThemeEngine : public QObject {
    Q_OBJECT

  private slots:
    void applyFromImagePublishesPortedTokens();
    void everyTokenIsAValidColor();
    void colorMixMatchesHandComputedValues();
    void alphaChangeRepublishesBackground();
    void resetPublishesDefaultBackground();
    void remoteUrlIsIgnored();

  private:
    QTemporaryDir m_dir;
};

void TstThemeEngine::applyFromImagePublishesPortedTokens() {
    QVERIFY(m_dir.isValid());
    const QUrl url = writeSolidImage(m_dir.filePath(QStringLiteral("solid.png")));
    ThemeEngine engine;
    QSignalSpy colors(&engine, &ThemeEngine::colorsChanged);

    engine.applyFromImage(url);

    QCOMPARE(colors.count(), 1);
    const QVariantMap tokens = colors.first().first().toMap();
    compareColor(tokenColor(tokens, kBackgroundToken), QColor(102, 0, 0));
    compareColor(tokenColor(tokens, kRawRgbToken), QColor(255, 0, 0));
    compareColor(tokenColor(tokens, QStringLiteral("--text-color")), QColor(255, 255, 255, 222));
    QCOMPARE(engine.palette().first().toString(), QStringLiteral("#ff0000"));
}

void TstThemeEngine::everyTokenIsAValidColor() {
    QVERIFY(m_dir.isValid());
    const QUrl url = writeSolidImage(m_dir.filePath(QStringLiteral("valid.png")));
    ThemeEngine engine;
    QSignalSpy colors(&engine, &ThemeEngine::colorsChanged);

    engine.applyFromImage(url);

    QCOMPARE(colors.count(), 1);
    const QVariantMap tokens = colors.first().first().toMap();
    QCOMPARE(tokens.size(), 16);
    for (auto it = tokens.cbegin(); it != tokens.cend(); ++it) {
        const QColor color = it.value().value<QColor>();
        QVERIFY2(color.isValid(), qPrintable(it.key()));
        if (it.key() == kTextInverseToken) {
            continue;
        }
        QVERIFY2(color.red() || color.green() || color.blue(), qPrintable(it.key()));
    }
    compareColor(tokenColor(tokens, kTextInverseToken), QColor(0, 0, 0, 222));
}

void TstThemeEngine::colorMixMatchesHandComputedValues() {
    QVERIFY(m_dir.isValid());
    const QUrl url = writeSolidImage(m_dir.filePath(QStringLiteral("mix.png")));
    ThemeEngine engine;
    QSignalSpy colors(&engine, &ThemeEngine::colorsChanged);

    engine.applyFromImage(url);

    QCOMPARE(colors.count(), 1);
    const QVariantMap tokens = colors.first().first().toMap();
    // color-mix(in srgb, rgb(255,0,0), black 30%) = (255*0.7, 0, 0)
    compareColor(tokenColor(tokens, QStringLiteral("--btn-primary-bg")), QColor::fromRgbF(0.7, 0.0, 0.0));
    // color-mix(in srgb, rgb(102,0,0), white 10%) = (102*0.9+255*0.1, 255*0.1, 255*0.1) = (117.3, 25.5, 25.5)
    compareColor(tokenColor(tokens, QStringLiteral("--bg-modal")),
                 QColor::fromRgbF(117.3 / 255.0, 25.5 / 255.0, 25.5 / 255.0));
}

void TstThemeEngine::alphaChangeRepublishesBackground() {
    QVERIFY(m_dir.isValid());
    const QUrl url = writeSolidImage(m_dir.filePath(QStringLiteral("alpha.png")));
    ThemeEngine engine;
    engine.applyFromImage(url);
    QSignalSpy colors(&engine, &ThemeEngine::colorsChanged);

    engine.setAlpha(kHalfAlpha);

    QCOMPARE(colors.count(), 1);
    const QVariantMap tokens = colors.first().first().toMap();
    compareColor(tokenColor(tokens, kBackgroundToken), QColor::fromRgbF(102.0 / 255.0, 0.0, 0.0, kHalfAlpha));
}

void TstThemeEngine::resetPublishesDefaultBackground() {
    ThemeEngine engine;
    QSignalSpy colors(&engine, &ThemeEngine::colorsChanged);

    engine.reset();

    QCOMPARE(colors.count(), 1);
    const QVariantMap tokens = colors.first().first().toMap();
    QCOMPARE(tokens.size(), 1);
    compareColor(tokenColor(tokens, kBackgroundToken), QColor(29, 29, 29));
}

void TstThemeEngine::remoteUrlIsIgnored() {
    ThemeEngine engine;
    QSignalSpy colors(&engine, &ThemeEngine::colorsChanged);
    engine.applyFromImage(QUrl(QStringLiteral("https://example.invalid/image.png")));
    QCOMPARE(colors.count(), 0);
}

WPE_REGISTER_TEST(TstThemeEngine)
#include "tst_theme_engine.moc"
