#include "workshop_model.h"
#include "../preview/test_strip_fixture.h"

#include <QBuffer>
#include <QHostAddress>
#include <QImage>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTcpServer>
#include <QTcpSocket>
#include <QtQml/qqml.h>
#include <QtQuickTest>

// ============================
// Config
// ============================

namespace {

constexpr char kModuleUri[] = "LwpeGui.Models";
constexpr int kModuleMajor = 1;
constexpr int kModuleMinor = 0;
constexpr char kTypeName[] = "WorkshopModel";
constexpr int kStaticImageSize = 64;

} // namespace

// ============================
// Entry point
// ============================

class WorkshopSetup : public QObject {
    Q_OBJECT

  public:
    WorkshopSetup() {
        m_gifBytes = preview_test::animatedGifBytes();
        QImage image(kStaticImageSize, kStaticImageSize, QImage::Format_ARGB32);
        image.fill(Qt::red);
        QBuffer buffer(&m_pngBytes);
        buffer.open(QIODevice::WriteOnly);
        image.save(&buffer, "PNG");
        connect(&m_server, &QTcpServer::newConnection, this, [this] {
            while (QTcpSocket *socket = m_server.nextPendingConnection()) {
                connect(socket, &QTcpSocket::readyRead, this, [this, socket] {
                    const QByteArray request = socket->readAll();
                    const bool isGif = request.contains(".gif");
                    const QByteArray &body = isGif ? m_gifBytes : m_pngBytes;
                    const QByteArray header = QByteArray("HTTP/1.1 200 OK\r\nContent-Type: ")
                                              + (isGif ? "image/gif" : "image/png")
                                              + "\r\nContent-Length: " + QByteArray::number(body.size())
                                              + "\r\nConnection: close\r\n\r\n";
                    socket->write(header + body);
                    socket->flush();
                    socket->disconnectFromHost();
                });
                connect(socket, &QTcpSocket::disconnected, socket, &QObject::deleteLater);
            }
        });
    }

  public slots:
    void qmlEngineAvailable(QQmlEngine *engine) {
        qmlRegisterType<WorkshopModel>(kModuleUri, kModuleMajor, kModuleMinor, kTypeName);
        m_server.listen(QHostAddress::LocalHost, 0);
        const QString base = QStringLiteral("http://127.0.0.1:%1").arg(m_server.serverPort());
        engine->rootContext()->setContextProperty(QStringLiteral("workshopGifHttpUrl"),
                                                  base + QStringLiteral("/animated.gif"));
        engine->rootContext()->setContextProperty(QStringLiteral("workshopStaticHttpUrl"),
                                                  base + QStringLiteral("/static.png"));
    }

  private:
    QTcpServer m_server;
    QByteArray m_gifBytes;
    QByteArray m_pngBytes;
};

QUICK_TEST_MAIN_WITH_SETUP(lwpe_gui_workshop, WorkshopSetup)

#include "tst_main.moc"
