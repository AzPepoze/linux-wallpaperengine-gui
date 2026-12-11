#pragma once

#include "SteamAdapter.h"
#include "SteamService.h"

#include <QPointer>
#include <QTimer>

#include <memory>

namespace lwpe_gui::steam {

class AdapterSteamService : public SteamService
{
    Q_OBJECT

public:
    explicit AdapterSteamService(std::unique_ptr<SteamAdapter> adapter, QObject* parent = nullptr);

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
    int beginRequest();
    int completeNow(const QVariant& result, const QString& error = {});
    void endRequest(int requestId, const QVariant& result, const QString& error);
    template <typename T, typename Mapper>
    ResultCallback<T> replyWith(int requestId, Mapper toVariant);
    void startDownloadWatch();
    void updatePump();
    void onPumpTick();
    void pollDownloads();

    std::unique_ptr<SteamAdapter> m_adapter;
    QTimer m_pump;
    bool m_ready = false;
    int m_pendingRequests = 0;
    int m_nextRequestId = 1;
    bool m_watchingDownloads = false;
    int m_ticksSincePoll = 0;
};

} // namespace lwpe_gui::steam
