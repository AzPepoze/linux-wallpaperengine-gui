#pragma once

#include <QQmlNetworkAccessManagerFactory>
#include <QString>

class NetworkFactory : public QQmlNetworkAccessManagerFactory {
  public:
    NetworkFactory();
    QNetworkAccessManager *create(QObject *parent) override;

  private:
    QString m_cacheRoot;
};
