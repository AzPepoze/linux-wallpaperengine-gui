#pragma once

#include "SteamAdapter.h"

#include <QByteArray>
#include <QElapsedTimer>
#include <QStringList>

#include <functional>
#include <optional>
#include <vector>

namespace lwpe_gui::steam {

struct FakeSubscription {
    quint64 id = 0;
    quint32 state = 0;
    std::optional<SteamDownloadInfo> download;
};

class FakeAdapter final : public SteamAdapter
{
public:
    explicit FakeAdapter(const QByteArray& cannedJson);

    void setInitFailure(const QString& reason);
    void setSubscribeFailure(const QString& reason);
    void setDeferred(bool deferred);
    void setQueryDelayMs(int delayMs);
    void setQueryHandler(std::function<SteamResult<SteamPage>(const SteamQuery&)> handler);
    void flush();
    const QStringList& callLog() const;
    const QList<quint64>& downloadRequests() const;

    bool initialize(quint32 appId) override;
    QString unavailableReason() const override;
    void pumpCallbacks() override;
    void getItems(const QList<quint64>& ids, ResultCallback<QList<SteamItem>> done) override;
    void getItem(quint64 id, ResultCallback<std::optional<SteamItem>> done) override;
    void getAllItems(const SteamQuery& query, ResultCallback<SteamPage> done) override;
    void subscribe(quint64 id, ResultCallback<bool> done) override;
    void unsubscribe(quint64 id, ResultCallback<bool> done) override;
    bool downloadItem(quint64 id) override;
    QList<quint64> subscribedItems() const override;
    quint32 itemState(quint64 id) const override;
    std::optional<SteamDownloadInfo> downloadInfo(quint64 id) const override;
    std::optional<SteamInstallInfo> installInfo(quint64 id) const override;

private:
    void defer(std::function<void()> step);
    void log(const QString& entry);
    const SteamItem* findItem(quint64 id) const;
    FakeSubscription* findSubscription(quint64 id);
    const FakeSubscription* findSubscription(quint64 id) const;
    SteamResult<SteamPage> cannedPage(int page) const;

    struct DelayedStep {
        qint64 dueMs = 0;
        std::function<void()> step;
    };

    QList<SteamItem> m_items;
    QList<FakeSubscription> m_subscriptions;
    QString m_initFailure;
    QString m_subscribeFailure;
    bool m_deferred = false;
    int m_queryDelayMs = 0;
    QElapsedTimer m_clock;
    std::vector<std::function<void()>> m_queued;
    std::vector<DelayedStep> m_delayed;
    std::function<SteamResult<SteamPage>(const SteamQuery&)> m_queryHandler;
    QStringList m_callLog;
    QList<quint64> m_downloadRequests;
};

} // namespace lwpe_gui::steam
