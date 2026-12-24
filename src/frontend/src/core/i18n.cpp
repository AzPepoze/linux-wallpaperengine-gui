#include "i18n.h"

#include "log_categories.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QLocale>
#include <QRegularExpression>
#include <QStringList>
#include <QStringView>

// ============================
// Config
// ============================

namespace {

constexpr char kResourceLocalesRoot[] = ":/i18n/locales";
constexpr char kFallbackCode[] = "en";
constexpr char kKeySeparator[] = ".";
constexpr char kNytPrefixPattern[] = "^\\[NYT_[A-Z]+\\]\\s*";
constexpr char kPlaceholderPattern[] = "\\{(\\w+)\\}";

const QHash<QString, QString> kEnglishOnlyText{
    {QStringLiteral("settings.general.language"), QStringLiteral("Language")},
    {QStringLiteral("settings.general.languageDesc"), QStringLiteral("Select display language")},
};

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString stripNytPrefix(const QString &text) {
    static const QRegularExpression prefix(QString::fromLatin1(kNytPrefixPattern));
    QString result = text;
    result.remove(prefix);
    return result;
}

QString interpolate(const QString &text, const QVariantMap &params) {
    static const QRegularExpression placeholder(QString::fromLatin1(kPlaceholderPattern));
    QString result;
    qsizetype last = 0;
    QRegularExpressionMatchIterator it = placeholder.globalMatch(text);
    while (it.hasNext()) {
        const QRegularExpressionMatch match = it.next();
        const QString name = match.captured(1);
        result += QStringView(text).mid(last, match.capturedStart() - last);
        result += params.contains(name) ? params.value(name).toString() : match.captured(0);
        last = match.capturedEnd();
    }
    result += QStringView(text).mid(last);
    return result;
}

bool lookupString(const QJsonObject &dictionary, const QString &key, QString &out) {
    QJsonValue current = dictionary;
    const QStringList segments = key.split(QLatin1String(kKeySeparator));
    for (const QString &segment : segments) {
        if (!current.isObject()) {
            return false;
        }
        current = current.toObject().value(segment);
    }
    if (!current.isString()) {
        return false;
    }
    out = current.toString();
    return true;
}

} // namespace

// ============================
// Main logic
// ============================

I18n::I18n(QObject *parent) : QObject(parent) {
    loadDictionaries();
    m_language = detectCode();
}

QString I18n::language() const {
    return m_language;
}

void I18n::setLanguage(const QString &code) {
    if (code == m_language || !m_dictionaries.contains(code)) {
        return;
    }
    m_language = code;
    emit languageChanged();
    ++m_revision;
    emit revisionChanged();
}

int I18n::revision() const {
    return m_revision;
}

QString I18n::t(const QString &key, const QVariantMap &params) const {
    if (kEnglishOnlyText.contains(key)) {
        return interpolate(kEnglishOnlyText.value(key), params);
    }

    const QJsonObject dictionary = m_dictionaries.value(m_language);
    QString text;
    if (lookupString(dictionary, key, text)) {
        return interpolate(stripNytPrefix(text), params);
    }

    const QJsonObject fallback = m_dictionaries.value(QString::fromLatin1(kFallbackCode));
    if (lookupString(fallback, key, text)) {
        return interpolate(stripNytPrefix(text), params);
    }
    return interpolate(key, params);
}

void I18n::applyPreferred(const QString &savedCode) {
    setLanguage(resolveCode(savedCode));
}

void I18n::loadDictionaries() {
    Q_INIT_RESOURCE(lwpe_gui_locales);
    const QDir root(QString::fromLatin1(kResourceLocalesRoot));
    const QStringList codes = root.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &code : codes) {
        QJsonObject dictionary;
        const QDir languageDir(root.filePath(code));
        const QStringList files = languageDir.entryList({QStringLiteral("*.json")}, QDir::Files);
        for (const QString &file : files) {
            QFile source(languageDir.filePath(file));
            if (!source.open(QIODevice::ReadOnly)) {
                qCWarning(lcI18n) << "Cannot open locale file:" << source.fileName();
                continue;
            }
            const QJsonDocument document = QJsonDocument::fromJson(source.readAll());
            const QString ns = QFileInfo(file).completeBaseName();
            dictionary.insert(ns, document.object());
        }
        m_dictionaries.insert(code, dictionary);
    }
}

QString I18n::resolveCode(const QString &savedCode) const {
    if (m_dictionaries.contains(savedCode)) {
        return savedCode;
    }
    return detectCode();
}

QString I18n::detectCode() const {
    const QString primary = QLocale::system().bcp47Name().split(QLatin1Char('-')).first().toLower();
    if (m_dictionaries.contains(primary)) {
        return primary;
    }
    return QString::fromLatin1(kFallbackCode);
}
