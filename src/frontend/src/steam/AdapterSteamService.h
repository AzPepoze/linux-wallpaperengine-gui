#pragma once

#include "SteamAdapter.h"
#include "SteamService.h"

#include <QFuture>
#include <QFutureWatcher>
#include <QPointer>
#include <QTimer>

#include <memory>

namespace lwpe_gui::steam {

class AdapterSteamService : public SteamService
{
    Q_OBJECT

public:
    explicit AdapterSteamService(std::unique_ptr<SteamAdapter> adapter, QObject* parent = nullptr);
    ~AdapterSteamService() override;

    bool available() override;
    QString reason() override;
    bool isPumping() const;

    int isRunning() override;
    int getItems(const QStringList& fileIds) override;
    int query(const QVariantMap& options) override;
    int getItem(const QString& fileId) override;
    int subscribe(const QString& fileId) override;
    int unsubscribe(const QString& fileId) override;
    int downloadInfo(const QString& fileId) override;
    int installInfo(const QString& fileId) override;
    int subscribedItems() override;
    int downloadingItems() override;

private:
    bool ensureReady();
    void startInit();
    void onInitFinished();
    int beginRequest();
    int completeNow(const QVariant& result, const QString& error = {});
    void endRequest(int requestId, const QVariant& result, const QString& error);
    template <typename T, typename Mapper>
    ResultCallback<T> replyWith(int requestId, Mapper toVariant);
    void requestDownload(quint64 id);
    void startDownloadWatch();
    void updatePump();
    void onPumpTick();
    void pollDownloads();

    std::unique_ptr<SteamAdapter> m_adapter;
    QTimer m_pump;
    QFuture<bool> m_init;
    QFutureWatcher<bool> m_initWatcher;
    bool m_initializing = false;
    bool m_ready = false;
    int m_pendingRequests = 0;
    int m_nextRequestId = 1;
    bool m_watchingDownloads = false;
    int m_ticksSincePoll = 0;
};

} // namespace lwpe_gui::steam
