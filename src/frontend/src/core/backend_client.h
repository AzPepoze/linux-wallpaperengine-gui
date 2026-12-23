#pragma once

#include <QByteArray>
#include <QHash>
#include <QJsonObject>
#include <QJSValue>
#include <QJsonValue>
#include <QLocalSocket>
#include <QObject>
#include <QString>
#include <QVariant>

#include <functional>

class QJSEngine;

class BackendClient : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ isConnected NOTIFY connectedChanged)
    Q_PROPERTY(QString initialView READ initialView CONSTANT)

  public:
    using Callback = std::function<void(QJsonValue result, QString error)>;

    explicit BackendClient(const QString &socketPath = defaultSocketPath(), QObject *parent = nullptr);
    ~BackendClient() override;

    static QString defaultSocketPath();
    static QString previewUrl(const QString &previewPath);

    bool isConnected() const;
    QString initialView() const;
    void call(const QString &method, const QJsonObject &params, Callback callback);
    void setScriptEngine(QJSEngine *engine);

    Q_INVOKABLE void request(const QString &method, const QJSValue &params, const QJSValue &callback);
    Q_INVOKABLE void notifyClosing();

  signals:
    void connectedChanged();
    void backendEvent(QString method, QJsonValue params);

  private:
    void send(const QString &method, const QJsonValue &params, Callback callback);
    void attemptConnect();
    void handleConnected();
    void handleDisconnected();
    void handleReadyRead();
    void handleSocketError();
    void processLine(const QByteArray &line);
    void failPending(const QString &error);

    QString m_socketPath;
    QString m_initialView;
    QLocalSocket m_socket;
    QByteArray m_buffer;
    QHash<qint64, Callback> m_pending;
    qint64 m_nextId = 1;
    int m_attempts = 0;
    QJSEngine *m_scriptEngine = nullptr;
    bool m_connected = false;
};
