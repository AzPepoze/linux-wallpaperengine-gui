#include "FakeAdapter.h"

#include "SteamConstants.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonValue>

#include <algorithm>
#include <utility>

namespace lwpe_gui::steam {

// ============================
// Config
// ============================

namespace {

    constexpr char kItemsKey[] = "items";
    constexpr char kSubscriptionsKey[] = "subscriptions";
    constexpr char kInstalledFolderFormat[] = "fake/%1";

} // namespace

// ============================
// Helpers
// ============================

namespace {

    SteamItem parseItem(const QJsonObject& object)
    {
        SteamItem item;
        item.publishedFileId = object.value("publishedFileId").toString().toULongLong();
        item.title = object.value("title").toString();
        item.description = object.value("description").toString();
        item.previewUrl = object.value("previewUrl").toString();
        for (const QJsonValue& tag : object.value("tags").toArray()) {
            item.tags.append(tag.toString());
        }
        item.timeCreated = object.value("timeCreated").toVariant().toLongLong();
        item.timeUpdated = object.value("timeUpdated").toVariant().toLongLong();
        item.numSubscriptions = object.value("numSubscriptions").toVariant().toULongLong();
        item.numFavorites = object.value("numFavorites").toVariant().toULongLong();
        item.numUniqueWebsiteViews = object.value("numUniqueWebsiteViews").toVariant().toULongLong();
        return item;
    }

    FakeSubscription parseSubscription(const QJsonObject& object)
    {
        FakeSubscription subscription;
        subscription.id = object.value("fileId").toString().toULongLong();
        subscription.state = object.value("state").toVariant().toUInt();
        if (object.contains("total")) {
            subscription.download = SteamDownloadInfo {
                object.value("current").toVariant().toULongLong(),
                object.value("total").toVariant().toULongLong(),
            };
        }
        return subscription;
    }

} // namespace

// ============================
// Main logic
// ============================

FakeAdapter::FakeAdapter(const QByteArray& cannedJson)
{
    m_clock.start();
    const QJsonObject root = QJsonDocument::fromJson(cannedJson).object();
    for (const QJsonValue& value : root.value(kItemsKey).toArray()) {
        m_items.append(parseItem(value.toObject()));
    }
    for (const QJsonValue& value : root.value(kSubscriptionsKey).toArray()) {
        m_subscriptions.append(parseSubscription(value.toObject()));
    }
}

void FakeAdapter::setInitFailure(const QString& reason) { m_initFailure = reason; }

void FakeAdapter::setSubscribeFailure(const QString& reason) { m_subscribeFailure = reason; }

void FakeAdapter::setDeferred(bool deferred) { m_deferred = deferred; }

void FakeAdapter::setQueryDelayMs(int delayMs) { m_queryDelayMs = qMax(0, delayMs); }

void FakeAdapter::setQueryHandler(std::function<SteamResult<SteamPage>(const SteamQuery&)> handler)
{
    m_queryHandler = std::move(handler);
}

void FakeAdapter::flush()
{
    while (!m_queued.empty() || !m_delayed.empty()) {
        std::vector<std::function<void()>> steps = std::exchange(m_queued, {});
        std::vector<DelayedStep> delayed = std::exchange(m_delayed, {});
        for (auto& step : steps) {
            step();
        }
        for (auto& delayedStep : delayed) {
            delayedStep.step();
        }
    }
}

const QStringList& FakeAdapter::callLog() const { return m_callLog; }

const QList<quint64>& FakeAdapter::downloadRequests() const { return m_downloadRequests; }

bool FakeAdapter::initialize(quint32) { return m_initFailure.isEmpty(); }

QString FakeAdapter::unavailableReason() const { return m_initFailure; }

void FakeAdapter::pumpCallbacks()
{
    std::vector<DelayedStep> due;
    for (auto it = m_delayed.begin(); it != m_delayed.end();) {
        if (it->dueMs <= m_clock.elapsed()) {
            due.push_back(std::move(*it));
            it = m_delayed.erase(it);
        } else {
            ++it;
        }
    }
    for (auto& step : due) {
        step.step();
    }
}

void FakeAdapter::getItems(const QList<quint64>& ids, ResultCallback<QList<SteamItem>> done)
{
    log(QStringLiteral("getItems count=%1").arg(ids.size()));
    QList<SteamItem> found;
    for (const quint64 id : ids) {
        if (const SteamItem* item = findItem(id)) {
            found.append(*item);
        }
    }
    defer([done, found] { done(okResult(found)); });
}

void FakeAdapter::getItem(quint64 id, ResultCallback<std::optional<SteamItem>> done)
{
    log(QStringLiteral("getItem %1").arg(id));
    std::optional<SteamItem> found;
    if (const SteamItem* item = findItem(id)) {
        found = *item;
    }
    defer([done, found] { done(okResult(found)); });
}

void FakeAdapter::getAllItems(const SteamQuery& query, ResultCallback<SteamPage> done)
{
    log(QStringLiteral("query page=%1 type=%2 item=%3").arg(query.page).arg(query.queryType).arg(query.itemType));
    const SteamResult<SteamPage> result = m_queryHandler ? m_queryHandler(query) : cannedPage(query.page);
    if (m_queryDelayMs > 0) {
        m_delayed.push_back(DelayedStep {m_clock.elapsed() + m_queryDelayMs, [done, result] { done(result); }});
        return;
    }
    defer([done, result] { done(result); });
}

void FakeAdapter::subscribe(quint64 id, ResultCallback<bool> done)
{
    log(QStringLiteral("subscribe %1").arg(id));
    if (!m_subscribeFailure.isEmpty()) {
        defer([done, reason = m_subscribeFailure] { done(failedResult<bool>(reason)); });
        return;
    }
    if (!findSubscription(id)) {
        m_subscriptions.append(FakeSubscription {id, 1, std::nullopt});
    }
    defer([done] { done(okResult(true)); });
}

void FakeAdapter::unsubscribe(quint64 id, ResultCallback<bool> done)
{
    log(QStringLiteral("unsubscribe %1").arg(id));
    m_subscriptions.removeIf([id](const FakeSubscription& s) { return s.id == id; });
    defer([done] { done(okResult(true)); });
}

bool FakeAdapter::downloadItem(quint64 id)
{
    log(QStringLiteral("downloadItem %1").arg(id));
    m_downloadRequests.append(id);
    return true;
}

QList<quint64> FakeAdapter::subscribedItems() const
{
    QList<quint64> ids;
    for (const FakeSubscription& subscription : m_subscriptions) {
        ids.append(subscription.id);
    }
    return ids;
}

quint32 FakeAdapter::itemState(quint64 id) const
{
    const FakeSubscription* subscription = findSubscription(id);
    return subscription ? subscription->state : 0;
}

std::optional<SteamDownloadInfo> FakeAdapter::downloadInfo(quint64 id) const
{
    const FakeSubscription* subscription = findSubscription(id);
    return subscription ? subscription->download : std::nullopt;
}

std::optional<SteamInstallInfo> FakeAdapter::installInfo(quint64 id) const
{
    const FakeSubscription* subscription = findSubscription(id);
    if (!subscription || subscription->download) {
        return std::nullopt;
    }
    return SteamInstallInfo {QString::fromLatin1(kInstalledFolderFormat).arg(id), 0, 0};
}

void FakeAdapter::defer(std::function<void()> step)
{
    if (m_deferred) {
        m_queued.push_back(std::move(step));
        return;
    }
    step();
}

void FakeAdapter::log(const QString& entry) { m_callLog.append(entry); }

const SteamItem* FakeAdapter::findItem(quint64 id) const
{
    const auto it = std::find_if(m_items.cbegin(), m_items.cend(),
                                 [id](const SteamItem& item) { return item.publishedFileId == id; });
    return it == m_items.cend() ? nullptr : &*it;
}

FakeSubscription* FakeAdapter::findSubscription(quint64 id)
{
    const auto it = std::find_if(m_subscriptions.begin(), m_subscriptions.end(),
                                 [id](const FakeSubscription& s) { return s.id == id; });
    return it == m_subscriptions.end() ? nullptr : &*it;
}

const FakeSubscription* FakeAdapter::findSubscription(quint64 id) const
{
    const auto it = std::find_if(m_subscriptions.cbegin(), m_subscriptions.cend(),
                                 [id](const FakeSubscription& s) { return s.id == id; });
    return it == m_subscriptions.cend() ? nullptr : &*it;
}

SteamResult<SteamPage> FakeAdapter::cannedPage(int page) const
{
    const qsizetype first = std::max<qsizetype>(0, static_cast<qsizetype>(page - 1) * kSteamPageSize);
    const qsizetype last = std::min<qsizetype>(m_items.size(), first + kSteamPageSize);
    SteamPage result;
    result.totalResults = static_cast<quint64>(m_items.size());
    for (qsizetype i = first; i < last; ++i) {
        result.items.append(m_items.at(i));
    }
    return okResult(result);
}

} // namespace lwpe_gui::steam
