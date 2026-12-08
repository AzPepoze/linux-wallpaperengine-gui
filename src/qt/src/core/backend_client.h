#pragma once

#include <QByteArray>
#include <QHash>
#include <QJsonObject>
#include <QJsonValue>
#include <QLocalSocket>
#include <QObject>
#include <QString>

#include <functional>

class BackendClient : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ isConnected NOTIFY connectedChanged)

  public:
    using Callback = std::function<void(QJsonValue result, QString error)>;

    explicit BackendClient(const QString &socketPath = defaultSocketPath(), QObject *parent = nullptr);
    ~BackendClient() override;

    static QString defaultSocketPath();
    static QString previewUrl(const QString &previewPath);

    bool isConnected() const;
    void call(const QString &method, const QJsonObject &params, Callback callback);

  signals:
    void connectedChanged();
    void event(QString method, QJsonValue params);

  private:
    void attemptConnect();
    void handleConnected();
    void handleDisconnected();
    void handleReadyRead();
    void handleSocketError();
    void processLine(const QByteArray &line);
    void failPending(const QString &error);

    QString m_socketPath;
    QLocalSocket m_socket;
    QByteArray m_buffer;
    QHash<qint64, Callback> m_pending;
    qint64 m_nextId = 1;
    int m_attempts = 0;
    bool m_connected = false;
};
