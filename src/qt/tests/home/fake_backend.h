#pragma once

#include "backend_client.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QTemporaryDir>
#include <QTest>

#include <memory>

// ============================
// Config
// ============================

namespace fake_backend {

constexpr int kWaitMs = 3000;

} // namespace fake_backend

// ============================
// Helpers
// ============================

class FakeBackend {
  public:
    FakeBackend() = default;

    bool start() {
        if (!listen()) {
            return false;
        }
        m_client = std::make_unique<BackendClient>(m_server.fullServerName());
        if (!QTest::qWaitFor([this] { return m_client->isConnected(); }, fake_backend::kWaitMs)) {
            return false;
        }
        return acceptPeer();
    }

    bool listen() { return m_dir.isValid() && m_server.listen(socketPath()); }

    QString socketPath() const { return m_dir.filePath(QStringLiteral("backend.sock")); }

    bool acceptPeer() {
        if (!m_server.waitForNewConnection(fake_backend::kWaitMs)) {
            return false;
        }
        m_peer = m_server.nextPendingConnection();
        return m_peer != nullptr;
    }

    BackendClient &client() { return *m_client; }

    QJsonObject nextRequest() {
        if (!QTest::qWaitFor([this] { return m_peer->canReadLine(); }, fake_backend::kWaitMs)) {
            return {};
        }
        return QJsonDocument::fromJson(m_peer->readLine()).object();
    }

    bool hasRequest(int waitMs = 100) {
        return QTest::qWaitFor([this] { return m_peer->canReadLine(); }, waitMs);
    }

    void reply(const QJsonObject &request, const QJsonValue &result) {
        write(QJsonObject{
            {QStringLiteral("id"), request.value(QStringLiteral("id")).toInt()},
            {QStringLiteral("result"), result},
        });
    }

    void replyError(const QJsonObject &request, const QString &error) {
        write(QJsonObject{
            {QStringLiteral("id"), request.value(QStringLiteral("id")).toInt()},
            {QStringLiteral("error"), error},
        });
    }

    void sendEvent(const QString &method, const QJsonValue &params) {
        write(QJsonObject{
            {QStringLiteral("method"), method},
            {QStringLiteral("params"), params},
        });
    }

  private:
    void write(const QJsonObject &message) {
        m_peer->write(QJsonDocument(message).toJson(QJsonDocument::Compact) + '\n');
    }

    QTemporaryDir m_dir;
    QLocalServer m_server;
    std::unique_ptr<BackendClient> m_client;
    QLocalSocket *m_peer = nullptr;
};
