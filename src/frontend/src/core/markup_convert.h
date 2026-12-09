#pragma once

#include <QObject>
#include <QString>

// Turns Steam workshop BBCode and HTML into Markdown with no raw HTML left in it.
QString markupToMarkdown(const QString &raw);

// Only http, https and steam links are allowed in rendered markup.
bool isSafeLinkUrl(const QString &url);

class MarkupConverter : public QObject {
    Q_OBJECT

  public:
    explicit MarkupConverter(QObject *parent = nullptr);

    Q_INVOKABLE QString toMarkdown(const QString &raw) const;
};
