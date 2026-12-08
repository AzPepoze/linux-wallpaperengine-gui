#pragma once

#include "fake_backend.h"

#include <QJSValue>
#include <QJsonObject>
#include <QObject>
#include <QString>
#include <QVariant>
#include <QVariantMap>

// ============================
// Config
// ============================

namespace request_probe {

constexpr int kMaxRequests = 32;

} // namespace request_probe

// ============================
// Main logic
// ============================

class RequestProbe : public QObject {
    Q_OBJECT

  public:
    explicit RequestProbe(FakeBackend *backend, QObject *parent = nullptr) : QObject(parent), m_backend(backend) {}

    Q_INVOKABLE QVariantMap expect(const QString &method) {
        for (int i = 0; i < request_probe::kMaxRequests; ++i) {
            const QJsonObject request = m_backend->nextRequest();
            if (request.isEmpty()) {
                break;
            }
            if (request.value(QStringLiteral("method")).toString() == method) {
                return request.toVariantMap();
            }
        }
        return {};
    }

    Q_INVOKABLE void reply(const QVariantMap &request, const QVariant &result) {
        QVariant plain = result;
        if (plain.userType() == qMetaTypeId<QJSValue>()) {
            plain = plain.value<QJSValue>().toVariant();
        }
        m_backend->reply(QJsonObject::fromVariantMap(request), QJsonValue::fromVariant(plain));
    }

  private:
    FakeBackend *m_backend;
};
