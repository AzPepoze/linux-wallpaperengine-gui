#include "AdapterSteamService.h"

#include "SteamItemMapper.h"
#include "SteamLogging.h"
#include "SteamQueryOptions.h"
#include "SteamQueryRunner.h"

#include <QtConcurrentRun>

namespace lwpe_gui::steam {

// ============================
// Types
// ============================

namespace {

    struct DownloadEntry {
        quint64 id = 0;
        SteamDownloadInfo info;
        quint32 state = 0;
    };

    struct ItemSnapshot {
        quint64 id = 0;
        quint32 state = 0;
        std::optional<SteamDownloadInfo> download;
    };

    // ============================
    // Helpers
    // ============================

    bool isDownloading(quint32 state) { return (state & (kStateDownloading | kStateDownloadPending)) != 0; }

    QList<ItemSnapshot> readSubscribed(const SteamAdapter& adapter)
    {
        QList<ItemSnapshot> items;
        for (const quint64 id : adapter.subscribedItems()) {
            const quint32 state = adapter.itemState(id);
            std::optional<SteamDownloadInfo> download;
            if (isDownloading(state)) {
                download = adapter.downloadInfo(id);
            }
            items.append(ItemSnapshot {id, state, download});
        }
        return items;
    }

    QList<DownloadEntry> downloadsOf(const QList<ItemSnapshot>& items)
    {
        QList<DownloadEntry> entries;
        for (const ItemSnapshot& item : items) {
            if (isDownloading(item.state) && item.download) {
                entries.append(DownloadEntry {item.id, *item.download, item.state});
            }
        }
        return entries;
    }

    QString downloadText(const std::optional<SteamDownloadInfo>& download)
    {
        if (!download) {
            return kLogDownloadNone;
        }
        return QStringLiteral("%1/%2").arg(download->current).arg(download->total);
    }

    void logItemPoll(const SteamAdapter& adapter, const ItemSnapshot& item)
    {
        if (!lcSteam().isDebugEnabled()) {
            return;
        }
        const QString installed = adapter.installInfo(item.id) ? kLogInstalledYes : kLogInstalledNo;
        const QString line = kLogItemPollFormat.arg(item.id).arg(item.state).arg(downloadText(item.download)).arg(installed);
        qCDebug(lcSteam) << line;
    }

    QVariant downloadEntryMap(const DownloadEntry& entry)
    {
        return QVariantMap {
            {"fileId", QString::number(entry.id)},
            {"current", QString::number(entry.info.current)},
            {"total", QString::number(entry.info.total)},
            {"state", entry.state},
        };
    }

    QVariant successReply(bool) { return QVariantMap {{"success", true}}; }

    const QString kConnectingReason = QStringLiteral("Connecting to Steam...");

    // ============================
    // Main logic
    // ============================

} // namespace

AdapterSteamService::AdapterSteamService(std::unique_ptr<SteamAdapter> adapter, QObject* parent)
    : SteamService(parent), m_adapter(std::move(adapter))
{
    m_pump.setInterval(kPumpIntervalMs);
    connect(&m_pump, &QTimer::timeout, this, &AdapterSteamService::onPumpTick);
    connect(&m_initWatcher, &QFutureWatcher<bool>::finished, this, &AdapterSteamService::onInitFinished);
}

AdapterSteamService::~AdapterSteamService()
{
    if (m_initializing) {
        m_initWatcher.waitForFinished();
    }
}

bool AdapterSteamService::available() { return ensureReady(); }

QString AdapterSteamService::reason()
{
    if (m_initializing) {
        return kConnectingReason;
    }
    return m_ready ? QString() : m_adapter->unavailableReason();
}

bool AdapterSteamService::isPumping() const { return m_pump.isActive(); }

bool AdapterSteamService::ensureReady()
{
    if (m_ready) {
        return true;
    }
    if (!m_initializing) {
        startInit();
    }
    return false;
}

void AdapterSteamService::startInit()
{
    m_initializing = true;
    m_init = QtConcurrent::run([this] { return m_adapter->initialize(kWallpaperEngineAppId); });
    m_initWatcher.setFuture(m_init);
}

void AdapterSteamService::onInitFinished()
{
    m_initializing = false;
    const bool ready = m_init.result();
    if (ready != m_ready) {
        m_ready = ready;
        emit availabilityChanged();
    }
    if (!m_ready) {
        qCDebug(lcSteam) << "Steam not available:" << m_adapter->unavailableReason();
    }
}

int AdapterSteamService::isRunning() { return completeNow(ensureReady()); }

int AdapterSteamService::getItems(const QStringList& fileIds)
{
    if (fileIds.isEmpty()) {
        return completeNow(QVariantList());
    }
    if (!ensureReady()) {
        return completeNow(QVariant(), kNotInitializedError);
    }
    const std::optional<QList<quint64>> ids = parseItemIds(fileIds);
    if (!ids) {
        return completeNow(QVariant(), kInvalidItemIdError);
    }
    const int requestId = beginRequest();
    m_adapter->getItems(*ids, replyWith<QList<SteamItem>>(
                                  requestId, [](const QList<SteamItem>& items) { return QVariant(toUiItems(items)); }));
    return requestId;
}

int AdapterSteamService::query(const QVariantMap& options)
{
    if (!ensureReady()) {
        return completeNow(QVariant(), kNotInitializedError);
    }
    const int requestId = beginRequest();
    runSteamQuery(*m_adapter, parseQueryOptions(options),
                  [self = QPointer(this), requestId](SteamResult<SteamPage> page) {
                      if (self) {
                          if (page.ok()) {
                              self->endRequest(requestId, QVariant(toUiQueryResult(page.value)), {});
                          } else {
                              self->endRequest(requestId, QVariant(), page.error);
                          }
                      }
                  });
    return requestId;
}

int AdapterSteamService::getItem(const QString& fileId)
{
    if (!ensureReady()) {
        return completeNow(QVariant(), kNotInitializedError);
    }
    const std::optional<quint64> id = parseItemId(fileId);
    if (!id) {
        return completeNow(QVariant(), kInvalidItemIdError);
    }
    const int requestId = beginRequest();
    m_adapter->getItem(*id, replyWith<std::optional<SteamItem>>(requestId, toUiItemOrNull));
    return requestId;
}

int AdapterSteamService::subscribe(const QString& fileId)
{
    if (!ensureReady()) {
        return completeNow(QVariant(), kNotInitializedError);
    }
    const std::optional<quint64> id = parseItemId(fileId);
    if (!id) {
        return completeNow(QVariant(), kInvalidItemIdError);
    }
    startDownloadWatch();
    const int requestId = beginRequest();
    const ResultCallback<bool> reply = replyWith<bool>(requestId, successReply);
    m_adapter->subscribe(*id, [self = QPointer(this), id, reply](SteamResult<bool> result) {
        if (self && result.ok()) {
            self->requestDownload(*id);
        }
        reply(result);
    });
    return requestId;
}

void AdapterSteamService::requestDownload(quint64 id)
{
    const bool started = m_adapter->downloadItem(id);
    qCInfo(lcSteam) << kLogDownloadRequested.arg(id) << started;
}

int AdapterSteamService::unsubscribe(const QString& fileId)
{
    if (!ensureReady()) {
        return completeNow(QVariant(), kNotInitializedError);
    }
    const std::optional<quint64> id = parseItemId(fileId);
    if (!id) {
        return completeNow(QVariant(), kInvalidItemIdError);
    }
    emit killWallpaperRequested(fileId);
    const int requestId = beginRequest();
    m_adapter->unsubscribe(*id, replyWith<bool>(requestId, successReply));
    return requestId;
}

int AdapterSteamService::downloadInfo(const QString& fileId)
{
    const std::optional<quint64> id = parseItemId(fileId);
    if (!ensureReady() || !id) {
        return completeNow(QVariant());
    }
    return completeNow(toUiDownloadInfo(m_adapter->downloadInfo(*id)));
}

int AdapterSteamService::installInfo(const QString& fileId)
{
    const std::optional<quint64> id = parseItemId(fileId);
    if (!ensureReady() || !id) {
        return completeNow(QVariant());
    }
    return completeNow(toUiInstallInfo(m_adapter->installInfo(*id)));
}

int AdapterSteamService::subscribedItems()
{
    if (!ensureReady()) {
        return completeNow(QStringList());
    }
    QStringList ids;
    for (const quint64 id : m_adapter->subscribedItems()) {
        ids.append(QString::number(id));
    }
    return completeNow(ids);
}

int AdapterSteamService::downloadingItems()
{
    if (!ensureReady()) {
        return completeNow(QVariantList());
    }
    QVariantList list;
    for (const DownloadEntry& entry : downloadsOf(readSubscribed(*m_adapter))) {
        list.append(downloadEntryMap(entry));
    }
    return completeNow(list);
}

int AdapterSteamService::beginRequest()
{
    ++m_pendingRequests;
    updatePump();
    return m_nextRequestId++;
}

int AdapterSteamService::completeNow(const QVariant& result, const QString& error)
{
    const int requestId = m_nextRequestId++;
    emit requestFinished(requestId, result, error);
    return requestId;
}

void AdapterSteamService::endRequest(int requestId, const QVariant& result, const QString& error)
{
    --m_pendingRequests;
    updatePump();
    emit requestFinished(requestId, result, error);
}

template <typename T, typename Mapper>
ResultCallback<T> AdapterSteamService::replyWith(int requestId, Mapper toVariant)
{
    return [self = QPointer(this), requestId, toVariant](SteamResult<T> result) {
        if (!self) {
            return;
        }
        const QVariant value = result.ok() ? toVariant(result.value) : QVariant();
        self->endRequest(requestId, value, result.error);
    };
}

void AdapterSteamService::startDownloadWatch()
{
    m_watchingDownloads = true;
    m_ticksSincePoll = 0;
    updatePump();
}

void AdapterSteamService::updatePump()
{
    const bool needed = m_pendingRequests > 0 || m_watchingDownloads;
    if (needed && !m_pump.isActive()) {
        m_pump.start();
    } else if (!needed && m_pump.isActive()) {
        m_pump.stop();
    }
}

void AdapterSteamService::onPumpTick()
{
    m_adapter->pumpCallbacks();
    if (!m_watchingDownloads) {
        return;
    }
    if (++m_ticksSincePoll < kDownloadPollTicks) {
        return;
    }
    m_ticksSincePoll = 0;
    pollDownloads();
}

void AdapterSteamService::pollDownloads()
{
    const QList<ItemSnapshot> items = readSubscribed(*m_adapter);
    const QList<DownloadEntry> entries = downloadsOf(items);
    for (const DownloadEntry& entry : entries) {
        emit downloadProgress(QString::number(entry.id), entry.info.current, entry.info.total);
    }
    for (const ItemSnapshot& item : items) {
        logItemPoll(*m_adapter, item);
    }
    if (entries.isEmpty()) {
        m_watchingDownloads = false;
        updatePump();
    }
}

} // namespace lwpe_gui::steam
