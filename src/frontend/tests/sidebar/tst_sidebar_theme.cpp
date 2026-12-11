#include "sidebar_theme.h"

#include <QImage>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QVariantList>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

constexpr int kSide = 32;
constexpr int kLargeWidth = 3840;
constexpr int kLargeHeight = 2160;
constexpr int kWaitMs = 5000;
constexpr int kSettleMs = 300;
const QString kDefaultBackground = QStringLiteral("#ff1e1e1e");
const QString kDefaultText = QStringLiteral("#deffffff");
const QString kStaticPrimary = QStringLiteral("#ff007bff");

} // namespace

// ============================
// Helpers
// ============================

namespace {

QUrl writeSolidPreview(QTemporaryDir &dir, const QColor &color, const QString &name = QStringLiteral("preview.png"),
                       const QSize &size = QSize(kSide, kSide)) {
    QImage image(size, QImage::Format_RGB32);
    image.fill(color);
    const QString path = dir.filePath(name);
    return image.save(path) ? QUrl::fromLocalFile(path) : QUrl();
}

QVariantList paletteFirst(const QVariantMap &tokens) {
    return tokens.value(QStringLiteral("palette")).toList().first().toList();
}

QVariantMap settledTokens(SidebarThemeProvider &provider, const QUrl &previewUrl) {
    QSignalSpy revisions(&provider, &SidebarThemeProvider::revisionChanged);
    provider.tokensFor(previewUrl, true);
    revisions.wait(kWaitMs);
    return provider.tokensFor(previewUrl, true);
}

} // namespace

// ============================
// Tests
// ============================

class TstSidebarTheme : public QObject {
    Q_OBJECT

  private slots:
    void staticTokensMatchShell();
    void dynamicWithoutPreviewUsesDefaults();
    void dynamicFromRedPreview();
    void dynamicFromDarkPreviewUsesLightAccent();
    void newPreviewKeepsOldColorsUntilReadyAndIgnoresStale();

  private:
    SidebarThemeProvider m_provider;
};

void TstSidebarTheme::staticTokensMatchShell() {
    const QVariantMap tokens = m_provider.tokensFor(QUrl(), false);
    QCOMPARE(tokens.value(QStringLiteral("dynamic")).toBool(), false);
    QCOMPARE(tokens.value(QStringLiteral("background")).toString(), kDefaultBackground);
    QCOMPARE(tokens.value(QStringLiteral("btnPrimaryBg")).toString(), kStaticPrimary);
    QCOMPARE(tokens.value(QStringLiteral("btnPrimaryHoverBg")).toString(), QStringLiteral("#ff53a6ff"));
    QCOMPARE(tokens.value(QStringLiteral("btnSecondaryBg")).toString(), QStringLiteral("#ff2a2a2a"));
    QCOMPARE(tokens.value(QStringLiteral("danger")).toString(), QStringLiteral("#ffef4444"));
    QVERIFY(tokens.value(QStringLiteral("palette")).toList().isEmpty());
}

void TstSidebarTheme::dynamicWithoutPreviewUsesDefaults() {
    const QVariantMap tokens = m_provider.tokensFor(QUrl(), true);
    QCOMPARE(tokens.value(QStringLiteral("dynamic")).toBool(), true);
    QCOMPARE(tokens.value(QStringLiteral("background")).toString(), kDefaultBackground);
    QCOMPARE(tokens.value(QStringLiteral("text")).toString(), kDefaultText);
    QCOMPARE(tokens.value(QStringLiteral("btnText")).toString(), kDefaultBackground);
    QCOMPARE(tokens.value(QStringLiteral("btnPrimaryBg")).toString(), kDefaultText);
    QVERIFY(tokens.value(QStringLiteral("palette")).toList().isEmpty());
}

void TstSidebarTheme::dynamicFromRedPreview() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QVariantMap tokens = settledTokens(m_provider, writeSolidPreview(dir, QColor(255, 0, 0)));

    QCOMPARE(tokens.value(QStringLiteral("background")).toString(), QStringLiteral("#ff4d0000"));
    QCOMPARE(tokens.value(QStringLiteral("text")).toString(), kDefaultText);
    QCOMPARE(tokens.value(QStringLiteral("btnPrimaryBg")).toString(), QStringLiteral("#ff000000"));
    QCOMPARE(tokens.value(QStringLiteral("btnText")).toString(), kDefaultText);
    QCOMPARE(tokens.value(QStringLiteral("borderColor")).toString(), QStringLiteral("#26ffffff"));

    const QVariantList palette = tokens.value(QStringLiteral("palette")).toList();
    QVERIFY(!palette.isEmpty());
    QCOMPARE(palette.first().toList(), (QVariantList{255, 0, 0}));
}

void TstSidebarTheme::dynamicFromDarkPreviewUsesLightAccent() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QVariantMap tokens = settledTokens(m_provider, writeSolidPreview(dir, QColor(0, 0, 80)));

    QCOMPARE(tokens.value(QStringLiteral("text")).toString(), kDefaultText);
    QCOMPARE(tokens.value(QStringLiteral("btnPrimaryBg")).toString(), QStringLiteral("#ffffffff"));
    QCOMPARE(tokens.value(QStringLiteral("btnText")).toString(), QStringLiteral("#de000000"));
    QCOMPARE(tokens.value(QStringLiteral("palette")).toList().first().toList(), (QVariantList{0, 0, 80}));
}

void TstSidebarTheme::newPreviewKeepsOldColorsUntilReadyAndIgnoresStale() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    SidebarThemeProvider provider;
    const QUrl red = writeSolidPreview(dir, QColor(255, 0, 0), QStringLiteral("red.png"));
    const QUrl blue = writeSolidPreview(dir, QColor(0, 0, 255), QStringLiteral("blue.png"));
    const QUrl green = writeSolidPreview(dir, QColor(0, 255, 0), QStringLiteral("green.png"));
    const QUrl largeRed =
        writeSolidPreview(dir, QColor(255, 0, 0), QStringLiteral("large_red.png"), QSize(kLargeWidth, kLargeHeight));

    const QVariantMap settled = settledTokens(provider, red);
    QCOMPARE(paletteFirst(settled), (QVariantList{255, 0, 0}));

    QSignalSpy revisions(&provider, &SidebarThemeProvider::revisionChanged);
    const QVariantMap pending = provider.tokensFor(blue, true);
    QCOMPARE(paletteFirst(pending), (QVariantList{255, 0, 0}));
    QCOMPARE(revisions.count(), 0);
    QVERIFY(revisions.wait(kWaitMs));
    QCOMPARE(revisions.count(), 1);
    QCOMPARE(paletteFirst(provider.tokensFor(blue, true)), (QVariantList{0, 0, 255}));

    revisions.clear();
    provider.tokensFor(largeRed, true);
    const QVariantMap pendingStale = provider.tokensFor(green, true);
    QCOMPARE(paletteFirst(pendingStale), (QVariantList{0, 0, 255}));
    QVERIFY(revisions.wait(kWaitMs));
    QTest::qWait(kSettleMs);
    QCOMPARE(revisions.count(), 1);
    QCOMPARE(paletteFirst(provider.tokensFor(green, true)), (QVariantList{0, 255, 0}));
}

LWPE_GUI_REGISTER_TEST(TstSidebarTheme)
#include "tst_sidebar_theme.moc"
