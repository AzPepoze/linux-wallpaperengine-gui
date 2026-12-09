#include "i18n.h"

#include <QStringList>
#include <QTest>
#include <QVariantMap>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const QString kRussian = QStringLiteral("ru");
const QString kEnglish = QStringLiteral("en");
const QString kUnknownCode = QStringLiteral("xx");

} // namespace

// ============================
// Tests
// ============================

class TstI18n : public QObject {
    Q_OBJECT

  private slots:
    void startsWithShippedLanguage();
    void looksUpDottedPathInNamespace();
    void stripsNytPrefix();
    void interpolatesNamedParams();
    void keepsUnknownPlaceholders();
    void unknownKeyReturnsKey();
    void englishOnlyKeysStayEnglish();
    void ignoresUnknownLanguage();
    void revisionIncrementsOnLanguageChange();
    void applyPreferredResolvesSavedCode();
};

void TstI18n::startsWithShippedLanguage() {
    const I18n i18n;
    const QStringList shipped{QStringLiteral("en"), QStringLiteral("ru"), QStringLiteral("th"),
                              QStringLiteral("zh")};
    QVERIFY(shipped.contains(i18n.language()));
}

void TstI18n::looksUpDottedPathInNamespace() {
    I18n i18n;
    i18n.setLanguage(kEnglish);
    QCOMPARE(i18n.t(QStringLiteral("settings.title")), QStringLiteral("Settings"));
    i18n.setLanguage(kRussian);
    QCOMPARE(i18n.t(QStringLiteral("settings.title")), QStringLiteral("Настройки"));
}

void TstI18n::stripsNytPrefix() {
    I18n i18n;
    i18n.setLanguage(kRussian);
    QCOMPARE(i18n.t(QStringLiteral("sidebar.apply")), QStringLiteral("Apply Wallpaper"));
}

void TstI18n::interpolatesNamedParams() {
    I18n i18n;
    i18n.setLanguage(kRussian);
    const QVariantMap percent{{QStringLiteral("percent"), 50}};
    QCOMPARE(i18n.t(QStringLiteral("workshop.actions.downloading"), percent), QStringLiteral("Загрузка 50%"));

    i18n.setLanguage(kEnglish);
    const QVariantMap count{{QStringLiteral("count"), 3}};
    QCOMPARE(i18n.t(QStringLiteral("workshop.controls.itemsFound"), count), QStringLiteral("3 items found"));
}

void TstI18n::keepsUnknownPlaceholders() {
    I18n i18n;
    i18n.setLanguage(kEnglish);
    QCOMPARE(i18n.t(QStringLiteral("workshop.controls.itemsFound")), QStringLiteral("{count} items found"));
}

void TstI18n::unknownKeyReturnsKey() {
    const I18n i18n;
    QCOMPARE(i18n.t(QStringLiteral("no.such.key")), QStringLiteral("no.such.key"));
}

void TstI18n::englishOnlyKeysStayEnglish() {
    I18n i18n;
    i18n.setLanguage(kRussian);
    QCOMPARE(i18n.t(QStringLiteral("settings.general.language")), QStringLiteral("Language"));
}

void TstI18n::ignoresUnknownLanguage() {
    I18n i18n;
    i18n.setLanguage(kEnglish);
    i18n.setLanguage(kUnknownCode);
    QCOMPARE(i18n.language(), kEnglish);
}

void TstI18n::revisionIncrementsOnLanguageChange() {
    I18n i18n;
    i18n.setLanguage(kEnglish);
    const int before = i18n.revision();
    i18n.setLanguage(kRussian);
    QCOMPARE(i18n.revision(), before + 1);
    i18n.setLanguage(kRussian);
    QCOMPARE(i18n.revision(), before + 1);
}

void TstI18n::applyPreferredResolvesSavedCode() {
    I18n i18n;
    i18n.applyPreferred(kRussian);
    QCOMPARE(i18n.language(), kRussian);
    i18n.applyPreferred(kUnknownCode);
    QVERIFY(i18n.language() != kUnknownCode);
}

WPE_REGISTER_TEST(TstI18n)
#include "tst_i18n.moc"
