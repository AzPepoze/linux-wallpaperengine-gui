#include "theme_engine.h"

#include <QColor>
#include <QImage>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>

// ============================
// Config
// ============================

namespace {

const QColor kSource(255, 0, 0);
constexpr int kImageSide = 128;
constexpr double kHalfAlpha = 0.5;
const QString kBackgroundToken = QStringLiteral("--bg-app");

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

} // namespace

// ============================
// Tests
// ============================

class TstThemeEngine : public QObject {
    Q_OBJECT

  private slots:
    void applyFromImagePublishesPortedTokens();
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
    QCOMPARE(tokens.value(kBackgroundToken).toString(), QStringLiteral("rgba(102,0,0, 1)"));
    QCOMPARE(tokens.value(QStringLiteral("--primary-raw-rgb")).toString(), QStringLiteral("255,0,0"));
    QCOMPARE(tokens.value(QStringLiteral("--text-color")).toString(),
             QStringLiteral("rgba(255,255,255,0.87)"));
    QCOMPARE(tokens.value(QStringLiteral("--btn-primary-bg")).toString(),
             QStringLiteral("color-mix(in srgb, rgb(255,0,0), black 30%)"));
    QCOMPARE(tokens.value(QStringLiteral("--bg-modal")).toString(),
             QStringLiteral("color-mix(in srgb, rgb(102,0,0), white 10%)"));
    QCOMPARE(engine.palette().first().toString(), QStringLiteral("#ff0000"));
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
    QCOMPARE(tokens.value(kBackgroundToken).toString(), QStringLiteral("rgba(102,0,0, 0.5)"));
}

void TstThemeEngine::resetPublishesDefaultBackground() {
    ThemeEngine engine;
    QSignalSpy colors(&engine, &ThemeEngine::colorsChanged);

    engine.reset();

    QCOMPARE(colors.count(), 1);
    const QVariantMap tokens = colors.first().first().toMap();
    QCOMPARE(tokens.size(), 1);
    QCOMPARE(tokens.value(kBackgroundToken).toString(), QStringLiteral("rgba(29, 29, 29, 1)"));
}

void TstThemeEngine::remoteUrlIsIgnored() {
    ThemeEngine engine;
    QSignalSpy colors(&engine, &ThemeEngine::colorsChanged);
    engine.applyFromImage(QUrl(QStringLiteral("https://example.invalid/image.png")));
    QCOMPARE(colors.count(), 0);
}

QTEST_APPLESS_MAIN(TstThemeEngine)
#include "tst_theme_engine.moc"
