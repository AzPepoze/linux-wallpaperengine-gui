#include "markup_convert.h"

#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const QString kScript = QStringLiteral("<script>alert('x')</script>");

} // namespace

// ============================
// Tests
// ============================

class TstMarkup : public QObject {
    Q_OBJECT

  private slots:
    void removesScriptBlocks();
    void convertsBold();
    void convertsItalicAndHeadings();
    void convertsLinksAndImages();
    void dropsUnsafeLinksAndImages();
    void stripsHtmlTags();
    void convertsLineBreaksAndRules();
    void convertsBigText();
    void convertsListsAndRemovesKnownTags();
    void keepsUnknownBrackets();
    void allowsOnlyWebAndSteamLinks();
};

void TstMarkup::removesScriptBlocks() {
    QCOMPARE(markupToMarkdown(kScript + QStringLiteral("Safe")), QStringLiteral("Safe"));
    QVERIFY(!markupToMarkdown(QStringLiteral("a<SCRIPT src=x>evil</script>b")).contains(QStringLiteral("evil")));
    QVERIFY(!markupToMarkdown(QStringLiteral("<style>p{}</style>ok")).contains(QStringLiteral("p{}")));
}

void TstMarkup::convertsBold() {
    QCOMPARE(markupToMarkdown(QStringLiteral("[b]Bold[/b] text")), QStringLiteral("**Bold** text"));
    QCOMPARE(markupToMarkdown(QStringLiteral("[B]Up[/B]")), QStringLiteral("**Up**"));
}

void TstMarkup::convertsItalicAndHeadings() {
    QCOMPARE(markupToMarkdown(QStringLiteral("[i]it[/i]")), QStringLiteral("*it*"));
    QCOMPARE(markupToMarkdown(QStringLiteral("[h2]Title[/h2]")), QStringLiteral("## Title"));
}

void TstMarkup::convertsLinksAndImages() {
    QCOMPARE(markupToMarkdown(QStringLiteral("[url=https://example.com]Site[/url]")),
             QStringLiteral("[Site](https://example.com)"));
    QCOMPARE(markupToMarkdown(QStringLiteral("[url]https://example.com[/url]")),
             QStringLiteral("[https://example.com](https://example.com)"));
    QCOMPARE(markupToMarkdown(QStringLiteral("[img]https://example.com/a.png[/img]")),
             QStringLiteral("![](https://example.com/a.png)"));
}

void TstMarkup::dropsUnsafeLinksAndImages() {
    QCOMPARE(markupToMarkdown(QStringLiteral("[url=javascript:alert(1)]x[/url]")), QStringLiteral("x"));
    QCOMPARE(markupToMarkdown(QStringLiteral("[img]javascript:alert(1)[/img]")), QString());
}

void TstMarkup::stripsHtmlTags() {
    QCOMPARE(markupToMarkdown(QStringLiteral("<b>bold</b> and <i>it</i>")), QStringLiteral("bold and it"));
    QCOMPARE(markupToMarkdown(QStringLiteral("<a href=\"javascript:x\">link</a>")), QStringLiteral("link"));
}

void TstMarkup::convertsLineBreaksAndRules() {
    QCOMPARE(markupToMarkdown(QStringLiteral("a<br>b")), QStringLiteral("a  \nb"));
    QCOMPARE(markupToMarkdown(QStringLiteral("a<hr/>b")), QStringLiteral("a\n\n---\n\nb"));
}

void TstMarkup::convertsBigText() {
    QCOMPARE(markupToMarkdown(QStringLiteral("<big>Short</big>")), QStringLiteral("## Short"));
    QCOMPARE(markupToMarkdown(QStringLiteral("<big>%1</big>").arg(QString(60, QLatin1Char('x')))),
             QStringLiteral("**%1**").arg(QString(60, QLatin1Char('x'))));
}

void TstMarkup::convertsListsAndRemovesKnownTags() {
    const QString result = markupToMarkdown(QStringLiteral("[list][*]One[*]Two[/list]"));
    QVERIFY(result.contains(QStringLiteral("- One\n- Two")));
    QCOMPARE(markupToMarkdown(QStringLiteral("[spoiler]x[/spoiler][quote]")), QStringLiteral("x"));
}

void TstMarkup::keepsUnknownBrackets() {
    QCOMPARE(markupToMarkdown(QStringLiteral("[Edit] later")), QStringLiteral("[Edit] later"));
}

void TstMarkup::allowsOnlyWebAndSteamLinks() {
    QVERIFY(isSafeLinkUrl(QStringLiteral("https://example.com")));
    QVERIFY(isSafeLinkUrl(QStringLiteral("http://example.com")));
    QVERIFY(isSafeLinkUrl(QStringLiteral("steam://url/CommunityFilePage/1")));
    QVERIFY(!isSafeLinkUrl(QStringLiteral("javascript:alert(1)")));
    QVERIFY(!isSafeLinkUrl(QStringLiteral("file:///etc/passwd")));
    QVERIFY(!isSafeLinkUrl(QString()));
}

LWPE_GUI_REGISTER_TEST(TstMarkup)
#include "tst_markup.moc"
