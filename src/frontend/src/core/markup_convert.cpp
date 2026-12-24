#include "markup_convert.h"

#include <QRegularExpression>

#include <functional>

// ============================
// Config
// ============================

namespace {

constexpr int kShortHeadingLength = 50;

const QRegularExpression::PatternOptions kCaseFreeDotAll =
    QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption;

const QRegularExpression kHtmlComment(QStringLiteral("<!--.*?-->"), QRegularExpression::DotMatchesEverythingOption);
const QRegularExpression kScriptOrStyle(QStringLiteral("<(script|style)\\b[^>]*>.*?(</\\1\\s*>|$)"), kCaseFreeDotAll);
const QRegularExpression kHorizontalRule(QStringLiteral("<hr\\s*/?>"), QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kLineBreak(QStringLiteral("<br\\s*/?>"), QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kBigText(QStringLiteral("<big>(.*?)</big>"), kCaseFreeDotAll);
const QRegularExpression kUrlWithLabel(QStringLiteral("\\[url=([^\\]]+)\\](.*?)\\[/url\\]"), kCaseFreeDotAll);
const QRegularExpression kUrlOnly(QStringLiteral("\\[url\\](.*?)\\[/url\\]"), kCaseFreeDotAll);
const QRegularExpression kImage(QStringLiteral("\\[img\\](.*?)\\[/img\\]"), kCaseFreeDotAll);
const QRegularExpression kBold(QStringLiteral("\\[b\\](.*?)\\[/b\\]"), kCaseFreeDotAll);
const QRegularExpression kItalic(QStringLiteral("\\[i\\](.*?)\\[/i\\]"), kCaseFreeDotAll);
const QRegularExpression kUnderline(QStringLiteral("\\[u\\](.*?)\\[/u\\]"), kCaseFreeDotAll);
const QRegularExpression kStrike(QStringLiteral("\\[(?:s|strike)\\](.*?)\\[/(?:s|strike)\\]"), kCaseFreeDotAll);
const QRegularExpression kCode(QStringLiteral("\\[code\\](.*?)\\[/code\\]"), kCaseFreeDotAll);
const QRegularExpression kHeading(QStringLiteral("\\[(h[1-3])\\](.*?)\\[/h[1-3]\\]"), kCaseFreeDotAll);
const QRegularExpression kListTag(QStringLiteral("\\[/?o?list\\]"), QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kListItem(QStringLiteral("\\[\\*\\]"));
const QRegularExpression kLeftoverBbcode(
    QStringLiteral(
        "\\[/"
        "?(?:b|i|u|s|strike|url|img|o?list|h[1-3]|quote|code|center|color|size|font|spoiler|noparse)(?:=[^\\]]*)?\\]"),
    QRegularExpression::CaseInsensitiveOption);
const QRegularExpression kHtmlTag(QStringLiteral("</?[A-Za-z][A-Za-z0-9]*[^>]*>"));
const QRegularExpression kSafeLink(QStringLiteral("^(https?|steam)://"), QRegularExpression::CaseInsensitiveOption);

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString replaceMatches(const QString &text, const QRegularExpression &pattern,
                       const std::function<QString(const QRegularExpressionMatch &)> &render) {
    QString result;
    qsizetype last = 0;
    QRegularExpressionMatchIterator it = pattern.globalMatch(text);
    while (it.hasNext()) {
        const QRegularExpressionMatch match = it.next();
        result.append(text.mid(last, match.capturedStart() - last));
        result.append(render(match));
        last = match.capturedEnd();
    }
    result.append(text.mid(last));
    return result;
}

QString convertBigText(const QString &text) {
    return replaceMatches(text, kBigText, [](const QRegularExpressionMatch &match) {
        const QString content = match.captured(1);
        if (content.length() < kShortHeadingLength) {
            return QStringLiteral("\n\n## ") + content + QStringLiteral("\n\n");
        }
        return QStringLiteral("\n\n**") + content + QStringLiteral("**\n\n");
    });
}

QString convertLinks(const QString &text) {
    const QString withLabel = replaceMatches(text, kUrlWithLabel, [](const QRegularExpressionMatch &match) {
        const QString url = match.captured(1).trimmed();
        const QString label = match.captured(2);
        return isSafeLinkUrl(url) ? QStringLiteral("[%1](%2)").arg(label, url) : label;
    });
    return replaceMatches(withLabel, kUrlOnly, [](const QRegularExpressionMatch &match) {
        const QString url = match.captured(1).trimmed();
        return isSafeLinkUrl(url) ? QStringLiteral("[%1](%1)").arg(url) : url;
    });
}

QString convertImages(const QString &text) {
    return replaceMatches(text, kImage, [](const QRegularExpressionMatch &match) {
        const QString url = match.captured(1).trimmed();
        return isSafeLinkUrl(url) ? QStringLiteral("![](%1)").arg(url) : QString();
    });
}

QString convertHeadings(const QString &text) {
    return replaceMatches(text, kHeading, [](const QRegularExpressionMatch &match) {
        const int level = match.captured(1).at(1).digitValue();
        return QStringLiteral("\n\n") + QString(level, QLatin1Char('#')) + QLatin1Char(' ') + match.captured(2)
               + QStringLiteral("\n\n");
    });
}

QString convertBbcodeStyles(QString text) {
    text.replace(kBold, QStringLiteral("**\\1**"));
    text.replace(kItalic, QStringLiteral("*\\1*"));
    text.replace(kUnderline, QStringLiteral("\\1"));
    text.replace(kStrike, QStringLiteral("~~\\1~~"));
    text.replace(kCode, QStringLiteral("`\\1`"));
    return convertHeadings(text);
}

QString convertBbcodeLists(QString text) {
    text.replace(kListTag, QStringLiteral("\n"));
    text.replace(kListItem, QStringLiteral("\n- "));
    return text;
}

QString convertBbcode(const QString &raw) {
    QString text = convertImages(convertLinks(raw));
    text = convertBbcodeStyles(text);
    text = convertBbcodeLists(text);
    return text.replace(kLeftoverBbcode, QString());
}

QString convertHtml(QString text) {
    text.replace(kHtmlComment, QString());
    text.replace(kScriptOrStyle, QString());
    text.replace(kHorizontalRule, QStringLiteral("\n\n---\n\n"));
    text = convertBigText(text);
    text.replace(kLineBreak, QStringLiteral("  \n"));
    return text.replace(kHtmlTag, QString());
}

} // namespace

// ============================
// Main logic
// ============================

QString markupToMarkdown(const QString &raw) {
    return convertBbcode(convertHtml(raw)).trimmed();
}

bool isSafeLinkUrl(const QString &url) {
    return kSafeLink.match(url.trimmed()).hasMatch();
}

// ============================
// Object
// ============================

MarkupConverter::MarkupConverter(QObject *parent) : QObject(parent) {}

QString MarkupConverter::toMarkdown(const QString &raw) const {
    return markupToMarkdown(raw);
}
