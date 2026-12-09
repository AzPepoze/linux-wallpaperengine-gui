#pragma once

#include <QBuffer>
#include <QColor>
#include <QHostAddress>
#include <QImage>
#include <QSet>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTimer>

// ============================
// Config
// ============================

namespace delayed_image_server {

constexpr int kDefaultReplyDelayMs = 1000;
constexpr int kFixtureImageSize = 64;
constexpr char kHost[] = "127.0.0.1";

// ============================
// Helpers
// ============================

inline QByteArray solidPngBytes(const QColor &color, int size = kFixtureImageSize) {
    QImage image(size, size, QImage::Format_ARGB32);
    image.fill(color);
    QByteArray bytes;
    QBuffer buffer(&bytes);
    buffer.open(QIODevice::WriteOnly);
    image.save(&buffer, "PNG");
    return bytes;
}

// Serves the given body after a delay, so tests can watch an image load.
class DelayedImageServer : public QTcpServer {
  public:
    explicit DelayedImageServer(QByteArray body, int delayMs = kDefaultReplyDelayMs, QObject *parent = nullptr)
        : QTcpServer(parent), m_body(std::move(body)), m_delayMs(delayMs) {
        connect(this, &QTcpServer::newConnection, this, [this] {
            while (hasPendingConnections()) {
                QTcpSocket *socket = nextPendingConnection();
                connect(socket, &QTcpSocket::readyRead, this, [this, socket] { scheduleReply(socket); });
            }
        });
    }

    bool listen() { return QTcpServer::listen(QHostAddress(QLatin1StringView(kHost))); }

    QString baseUrl() const { return QStringLiteral("http://%1:%2/").arg(QLatin1StringView(kHost)).arg(serverPort()); }

  private:
    void scheduleReply(QTcpSocket *socket) {
        if (m_scheduled.contains(socket)) {
            return;
        }
        m_scheduled.insert(socket);
        socket->readAll();
        QTimer::singleShot(m_delayMs, socket, [this, socket] {
            const QByteArray header =
                QStringLiteral("HTTP/1.1 200 OK\r\nContent-Type: image/png\r\nContent-Length: %1\r\n"
                               "Connection: close\r\n\r\n")
                    .arg(m_body.size())
                    .toLatin1();
            socket->write(header);
            socket->write(m_body);
            socket->flush();
            socket->disconnectFromHost();
        });
    }

    QByteArray m_body;
    int m_delayMs;
    QSet<QTcpSocket *> m_scheduled;
};

} // namespace delayed_image_server
