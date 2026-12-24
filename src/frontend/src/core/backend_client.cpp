#include "backend_client.h"
#include "env_fallback.h"
#include "log_categories.h"

#include <QDir>
#include <QJsonDocument>
#include <QJSEngine>
#include <QJsonParseError>
#include <QLatin1StringView>
#include <QTimer>
#include <QUrl>
#include <QtCore/qtenvironmentvariables.h>

#include <utility>

// ============================
// Config
// ============================

namespace {

constexpr int kMaxConnectAttempts = 10;
constexpr int kConnectRetryMs = 500;
constexpr char kSocketFileName[] = "linux-wallpaperengine-gui.sock";
constexpr char kInitialViewEnv[] = "LWPE_GUI_INITIAL_VIEW";
constexpr char kLegacyInitialViewEnv[] = "LWEG_INITIAL_VIEW";
constexpr QLatin1StringView kWallpaperPrefix{"wallpaper://"};

} // namespace

// ============================
// Main logic
// ============================

BackendClient::BackendClient(const QString &socketPath, QObject *parent)
    : QObject(parent),
      m_socketPath(socketPath),
      m_initialView(envWithLegacyFallback(kInitialViewEnv, kLegacyInitialViewEnv)) {
    connect(&m_socket, &QLocalSocket::connected, this, &BackendClient::handleConnected);
    connect(&m_socket, &QLocalSocket::disconnected, this, &BackendClient::handleDisconnected);
    connect(&m_socket, &QLocalSocket::readyRead, this, &BackendClient::handleReadyRead);
    connect(&m_socket, &QLocalSocket::errorOccurred, this, &BackendClient::handleSocketError);
    attemptConnect();
}

BackendClient::~BackendClient() {
    m_socket.disconnect(this);
    m_socket.abort();
}

QString BackendClient::defaultSocketPath() {
    return QDir::tempPath() + QLatin1Char('/') + QLatin1StringView(kSocketFileName);
}

QString BackendClient::previewUrl(const QString &previewPath) {
    if (!previewPath.startsWith(kWallpaperPrefix)) {
        return previewPath;
    }
    return QUrl::fromLocalFile(previewPath.mid(kWallpaperPrefix.size())).toString(QUrl::FullyEncoded);
}

bool BackendClient::isConnected() const {
    return m_connected;
}

QString BackendClient::initialView() const {
    return m_initialView;
}

void BackendClient::setScriptEngine(QJSEngine *engine) {
    m_scriptEngine = engine;
}

void BackendClient::call(const QString &method, const QJsonObject &params, Callback callback) {
    send(method, params, std::move(callback));
}

void BackendClient::request(const QString &method, const QJSValue &params, const QJSValue &callback) {
    send(method, QJsonValue::fromVariant(params.toVariant()),
         [this, method, callback](QJsonValue result, QString error) {
             if (!error.isEmpty()) {
                 qCWarning(lcBackend) << method << "failed:" << error;
             }
             if (!callback.isCallable() || !m_scriptEngine) {
                 return;
             }
             callback.call({m_scriptEngine->toScriptValue(result.toVariant()), m_scriptEngine->toScriptValue(error)});
         });
}

void BackendClient::notifyClosing() {
    send(QStringLiteral("ui-closing"), QJsonValue(), [](QJsonValue, QString) {});
}

void BackendClient::send(const QString &method, const QJsonValue &params, Callback callback) {
    if (!m_connected) {
        callback(QJsonValue(), QStringLiteral("Socket client not connected"));
        return;
    }

    const qint64 id = m_nextId++;
    m_pending.insert(id, std::move(callback));

    const QJsonObject message{
        {QStringLiteral("id"), id},
        {QStringLiteral("method"), method},
        {QStringLiteral("params"), params},
    };
    m_socket.write(QJsonDocument(message).toJson(QJsonDocument::Compact) + '\n');
    m_socket.flush();
}

void BackendClient::attemptConnect() {
    ++m_attempts;
    m_socket.connectToServer(m_socketPath);
}

void BackendClient::handleConnected() {
    m_connected = true;
    emit connectedChanged();
}

void BackendClient::handleDisconnected() {
    if (!m_connected) {
        return;
    }
    m_connected = false;
    m_buffer.clear();
    failPending(QStringLiteral("Socket disconnected"));
    emit connectedChanged();
}

void BackendClient::handleSocketError() {
    if (m_connected) {
        return;
    }
    if (m_attempts >= kMaxConnectAttempts) {
        qCWarning(lcBackend) << "Backend socket connection failed:" << m_socket.errorString();
        return;
    }
    QTimer::singleShot(kConnectRetryMs, this, [this] { attemptConnect(); });
}

void BackendClient::handleReadyRead() {
    m_buffer.append(m_socket.readAll());

    qsizetype newline = m_buffer.indexOf('\n');
    while (newline != -1) {
        const QByteArray line = m_buffer.left(newline);
        m_buffer.remove(0, newline + 1);
        if (!line.trimmed().isEmpty()) {
            processLine(line);
        }
        newline = m_buffer.indexOf('\n');
    }
}

void BackendClient::processLine(const QByteArray &line) {
    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(line, &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        qCWarning(lcBackend) << "Invalid line from backend:" << parseError.errorString();
        return;
    }

    const QJsonObject message = document.object();
    if (!message.contains(QStringLiteral("id"))) {
        const QString method = message.value(QStringLiteral("method")).toString();
        if (!method.isEmpty()) {
            emit backendEvent(method, message.value(QStringLiteral("params")));
        }
        return;
    }

    const qint64 id = static_cast<qint64>(message.value(QStringLiteral("id")).toDouble());
    if (!m_pending.contains(id)) {
        return;
    }
    Callback callback = m_pending.take(id);
    callback(message.value(QStringLiteral("result")), message.value(QStringLiteral("error")).toString());
}

void BackendClient::failPending(const QString &error) {
    const auto pending = std::exchange(m_pending, {});
    for (const Callback &callback : pending) {
        callback(QJsonValue(), error);
    }
}
