#include "sidebar_theme.h"

#include <QImage>
#include <QTemporaryDir>
#include <QTest>
#include <QVariantList>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

constexpr int kSide = 32;
const QString kDefaultBackground = QStringLiteral("#ff1e1e1e");
const QString kDefaultText = QStringLiteral("#deffffff");
const QString kStaticPrimary = QStringLiteral("#ff007bff");

} // namespace

// ============================
// Helpers
// ============================

namespace {

QUrl writeSolidPreview(QTemporaryDir &dir, const QColor &color) {
    QImage image(kSide, kSide, QImage::Format_RGB32);
    image.fill(color);
    const QString path = dir.filePath(QStringLiteral("preview.png"));
    return image.save(path) ? QUrl::fromLocalFile(path) : QUrl();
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
    const QVariantMap tokens = m_provider.tokensFor(writeSolidPreview(dir, QColor(255, 0, 0)), true);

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
    const QVariantMap tokens = m_provider.tokensFor(writeSolidPreview(dir, QColor(0, 0, 80)), true);

    QCOMPARE(tokens.value(QStringLiteral("text")).toString(), kDefaultText);
    QCOMPARE(tokens.value(QStringLiteral("btnPrimaryBg")).toString(), QStringLiteral("#ffffffff"));
    QCOMPARE(tokens.value(QStringLiteral("btnText")).toString(), QStringLiteral("#de000000"));
    QCOMPARE(tokens.value(QStringLiteral("palette")).toList().first().toList(), (QVariantList{0, 0, 80}));
}

WPE_REGISTER_TEST(TstSidebarTheme)
#include "tst_sidebar_theme.moc"
