#pragma once

#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QString>
#include <QVariantMap>

class I18n : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)

  public:
    explicit I18n(QObject *parent = nullptr);

    QString language() const;
    void setLanguage(const QString &code);
    int revision() const;

    Q_INVOKABLE QString t(const QString &key, const QVariantMap &params = {}) const;
    Q_INVOKABLE void applyPreferred(const QString &savedCode);

  signals:
    void languageChanged();
    void revisionChanged();

  private:
    void loadDictionaries();
    QString resolveCode(const QString &savedCode) const;
    QString detectCode() const;

    QHash<QString, QJsonObject> m_dictionaries;
    QString m_language;
    int m_revision = 0;
};
