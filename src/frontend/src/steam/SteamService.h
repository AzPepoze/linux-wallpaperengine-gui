#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariant>
#include <QVariantMap>

namespace lwpe_gui::steam {

// Async style: each call returns a request id; its result arrives on requestFinished.
class SteamService : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY availabilityChanged)
    Q_PROPERTY(QString reason READ reason NOTIFY availabilityChanged)

public:
    explicit SteamService(QObject* parent = nullptr);

    virtual bool available() = 0;
    virtual QString reason() = 0;

    Q_INVOKABLE virtual int isRunning() = 0;
    Q_INVOKABLE virtual int getItems(const QStringList& fileIds) = 0;
    Q_INVOKABLE virtual int query(const QVariantMap& options) = 0;
    Q_INVOKABLE virtual int getItem(const QString& fileId) = 0;
    Q_INVOKABLE virtual int subscribe(const QString& fileId) = 0;
    Q_INVOKABLE virtual int unsubscribe(const QString& fileId) = 0;
    Q_INVOKABLE virtual int downloadInfo(const QString& fileId) = 0;
    Q_INVOKABLE virtual int installInfo(const QString& fileId) = 0;
    Q_INVOKABLE virtual int subscribedItems() = 0;
    Q_INVOKABLE virtual int downloadingItems() = 0;

signals:
    void requestFinished(int requestId, const QVariant& result, const QString& error);
    void killWallpaperRequested(const QString& fileId);
    void downloadProgress(const QString& fileId, quint64 bytes, quint64 total);
    void availabilityChanged();
};

} // namespace lwpe_gui::steam
