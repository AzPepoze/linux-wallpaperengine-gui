#pragma once

#include "backend_client.h"

#include <QJsonDocument>
#include <QList>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QStringList>
#include <QTemporaryDir>
#include <QTest>

#include <memory>

// ============================
// Config
// ============================

namespace fake_backend {

constexpr int kWaitMs = 3000;
// Mirrors wallpaperBatchSize in the backend (internal/core/wallpaper/data.go).
constexpr int kWallpaperBatchSize = 50;

} // namespace fake_backend

// ============================
// Helpers
// ============================

inline QJsonObject wallpaperBatchEvent(int streamId, const QJsonObject &wallpapers, bool done) {
    return QJsonObject{
        {QStringLiteral("method"), QStringLiteral("wallpapers-batch")},
        {QStringLiteral("params"),
         QJsonObject{
             {QStringLiteral("streamId"), streamId},
             {QStringLiteral("wallpapers"), wallpapers},
             {QStringLiteral("done"), done},
         }},
    };
}

// The messages the backend sends for one load-wallpapers call: the reply (empty wallpapers, with the
// stream id), the list in batches of up to kWallpaperBatchSize, then a done event.
inline QList<QJsonObject> wallpaperStreamMessages(int requestId, const QJsonObject &wallpapers,
                                                  const QJsonObject &metadata = {}, int streamId = 1) {
    QJsonObject result = metadata;
    result.insert(QStringLiteral("success"), true);
    result.insert(QStringLiteral("wallpapers"), QJsonObject{});
    result.insert(QStringLiteral("streamId"), streamId);

    QList<QJsonObject> messages{QJsonObject{{QStringLiteral("id"), requestId}, {QStringLiteral("result"), result}}};
    const QStringList keys = wallpapers.keys();
    for (int start = 0; start < keys.size(); start += fake_backend::kWallpaperBatchSize) {
        QJsonObject batch;
        const int end = qMin(start + fake_backend::kWallpaperBatchSize, static_cast<int>(keys.size()));
        for (int index = start; index < end; ++index) {
            batch.insert(keys.at(index), wallpapers.value(keys.at(index)));
        }
        messages.append(wallpaperBatchEvent(streamId, batch, false));
    }
    messages.append(wallpaperBatchEvent(streamId, QJsonObject{}, true));
    return messages;
}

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

    // Answers with a canned result. load-wallpapers is streamed: its "wallpapers" value goes out in batches.
    void replyResult(const QJsonObject &request, const QJsonValue &result) {
        if (request.value(QStringLiteral("method")).toString() != QLatin1String("load-wallpapers")) {
            reply(request, result);
            return;
        }
        const QJsonObject object = result.toObject();
        replyWallpapers(request, object.value(QStringLiteral("wallpapers")).toObject(), object);
    }

    // Answers a load-wallpapers request the way the backend does: the reply, then the list as batches.
    void replyWallpapers(const QJsonObject &request, const QJsonObject &wallpapers, const QJsonObject &metadata = {},
                         int streamId = 1) {
        const int requestId = request.value(QStringLiteral("id")).toInt();
        for (const QJsonObject &message : wallpaperStreamMessages(requestId, wallpapers, metadata, streamId)) {
            write(message);
        }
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
