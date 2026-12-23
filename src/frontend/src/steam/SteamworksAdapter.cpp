#include "SteamworksAdapter.h"

#include "SteamApi.h"
#include "SteamConstants.h"
#include "SteamHomeLookup.h"
#include "SteamLogging.h"

#include <QSettings>
#include <QStringList>

#include <cstring>
#include <functional>
#include <map>
#include <optional>
#include <vector>

namespace lwpe_gui::steam {

// ============================
// Config
// ============================

namespace {

    const QString kCallFailedError = QStringLiteral("Steam request failed");
    const int kTagBufferSize = 256;
    const int kInstallFolderBufferSize = 4096;
    const uint32 kCachedResponseMaxAgeSeconds = 0;

    // ============================
    // Types
    // ============================

    using CallHandler = std::function<void(const void* result, bool failed)>;

    struct PendingCall {
        int callback = 0;
        size_t size = 0;
        CallHandler handler;
    };

    using PendingCalls = std::map<SteamAPICall_t, PendingCall>;

    // ============================
    // Helpers
    // ============================

    QString fixedString(const char* data, size_t size)
    {
        return QString::fromUtf8(data, qstrnlen(data, static_cast<qsizetype>(size)));
    }

    // libsteam_api.so only finds Steam through HOME, so HOME is swapped for the length of one scope.
    class ScopedHome {
    public:
        explicit ScopedHome(const QByteArray& home)
            : m_previous(qgetenv("HOME")), m_changed(home != m_previous)
        {
            if (m_changed) {
                qputenv("HOME", home);
            }
        }

        ~ScopedHome()
        {
            if (m_changed) {
                qputenv("HOME", m_previous);
            }
        }

        ScopedHome(const ScopedHome&) = delete;
        ScopedHome& operator=(const ScopedHome&) = delete;

    private:
        QByteArray m_previous;
        bool m_changed;
    };

    template <typename Result>
    Result copyFrom(const void* data)
    {
        Result value {};
        std::memcpy(&value, data, sizeof(Result));
        return value;
    }

    template <typename Result>
    PendingCall pendingFor(CallHandler handler)
    {
        return PendingCall {static_cast<int>(Result::k_iCallback), sizeof(Result), std::move(handler)};
    }

    void trackCall(PendingCalls& pending, SteamAPICall_t call, PendingCall entry)
    {
        if (call == k_uAPICallInvalid) {
            entry.handler(nullptr, true);
            return;
        }
        pending.emplace(call, std::move(entry));
    }

    QString readPreviewUrl(const SteamApi& api, ISteamUGC* ugc, UGCQueryHandle_t handle, uint32 index)
    {
        char url[k_cchPublishedFileURLMax] {};
        if (!api.ugcGetQueryPreviewUrl(ugc, handle, index, url, sizeof url)) {
            return {};
        }
        return fixedString(url, sizeof url);
    }

    QStringList readTags(const SteamApi& api, ISteamUGC* ugc, UGCQueryHandle_t handle, uint32 index)
    {
        QStringList tags;
        const uint32 count = api.ugcGetQueryNumTags(ugc, handle, index);
        for (uint32 tagIndex = 0; tagIndex < count; ++tagIndex) {
            char tag[kTagBufferSize] {};
            if (api.ugcGetQueryTag(ugc, handle, index, tagIndex, tag, sizeof tag)) {
                tags << fixedString(tag, sizeof tag);
            }
        }
        return tags;
    }

    quint64 readStatistic(const SteamApi& api, ISteamUGC* ugc, UGCQueryHandle_t handle, uint32 index,
                          EItemStatistic statistic)
    {
        uint64 value = 0;
        api.ugcGetQueryStatistic(ugc, handle, index, statistic, &value);
        return value;
    }

    std::optional<SteamItem> readItem(const SteamApi& api, ISteamUGC* ugc, UGCQueryHandle_t handle, uint32 index)
    {
        SteamUGCDetails_t details {};
        if (!api.ugcGetQueryResult(ugc, handle, index, &details)) {
            return std::nullopt;
        }

        SteamItem item;
        item.publishedFileId = details.m_nPublishedFileId;
        item.title = fixedString(details.m_rgchTitle, sizeof details.m_rgchTitle);
        item.description = fixedString(details.m_rgchDescription, sizeof details.m_rgchDescription);
        item.ownerSteamId = details.m_ulSteamIDOwner;
        item.previewUrl = readPreviewUrl(api, ugc, handle, index);
        item.tags = readTags(api, ugc, handle, index);
        item.timeCreated = details.m_rtimeCreated;
        item.timeUpdated = details.m_rtimeUpdated;
        item.numSubscriptions = readStatistic(api, ugc, handle, index, k_EItemStatistic_NumSubscriptions);
        item.numFavorites = readStatistic(api, ugc, handle, index, k_EItemStatistic_NumFavorites);
        item.numUniqueWebsiteViews = readStatistic(api, ugc, handle, index, k_EItemStatistic_NumUniqueWebsiteViews);
        item.fileSize =
            details.m_nFileSize > 0 ? static_cast<quint64>(details.m_nFileSize) : details.m_ulTotalFilesSize;
        item.numUpvotes = details.m_unVotesUp;
        return item;
    }

    SteamPage readPage(const SteamApi& api, ISteamUGC* ugc, UGCQueryHandle_t handle, uint32 count)
    {
        SteamPage page;
        for (uint32 index = 0; index < count; ++index) {
            if (std::optional<SteamItem> item = readItem(api, ugc, handle, index)) {
                page.items.append(std::move(*item));
            }
        }
        return page;
    }

    void finishQuery(const SteamApi& api, ISteamUGC* ugc, UGCQueryHandle_t handle, const void* data, bool failed,
                     const ResultCallback<SteamPage>& done)
    {
        if (failed || !data) {
            api.ugcReleaseQuery(ugc, handle);
            done(failedResult<SteamPage>(kCallFailedError));
            return;
        }

        const auto completed = copyFrom<SteamUGCQueryCompleted_t>(data);
        if (completed.m_eResult != k_EResultOK) {
            api.ugcReleaseQuery(ugc, handle);
            done(failedResult<SteamPage>(
                QStringLiteral("Steam query failed with result %1").arg(static_cast<int>(completed.m_eResult))));
            return;
        }

        SteamPage page = readPage(api, ugc, handle, completed.m_unNumResultsReturned);
        page.totalResults = completed.m_unTotalMatchingResults;
        page.nextCursor = QString::fromUtf8(completed.m_rgchNextCursor);
        api.ugcReleaseQuery(ugc, handle);
        done(okResult(std::move(page)));
    }

    void startQuery(const SteamApi& api, ISteamUGC* ugc, PendingCalls& pending, UGCQueryHandle_t handle,
                    ResultCallback<SteamPage> done)
    {
        if (handle == k_UGCQueryHandleInvalid) {
            done(failedResult<SteamPage>(kCallFailedError));
            return;
        }
        const SteamAPICall_t call = api.ugcSendQuery(ugc, handle);
        trackCall(pending, call,
                  pendingFor<SteamUGCQueryCompleted_t>(
                      [&api, ugc, handle, done = std::move(done)](const void* data, bool failed) {
                          finishQuery(api, ugc, handle, data, failed, done);
                      }));
    }

    void setReturnDetails(const SteamApi& api, ISteamUGC* ugc, UGCQueryHandle_t handle, bool longDescription)
    {
        api.ugcSetReturnMetadata(ugc, handle, true);
        api.ugcSetReturnAdditionalPreviews(ugc, handle, true);
        api.ugcSetReturnLongDescription(ugc, handle, longDescription);
    }

    void applyFilter(const SteamApi& api, ISteamUGC* ugc, UGCQueryHandle_t handle, const SteamTagFilter& filter)
    {
        for (const QString& tag : filter.requiredTags) {
            const QByteArray utf8 = tag.toUtf8();
            api.ugcAddRequiredTag(ugc, handle, utf8.constData());
        }
        for (const QString& tag : filter.excludedTags) {
            const QByteArray utf8 = tag.toUtf8();
            api.ugcAddExcludedTag(ugc, handle, utf8.constData());
        }
        api.ugcSetMatchAnyTag(ugc, handle, filter.matchAnyTag);
        if (!filter.searchText.isEmpty()) {
            const QByteArray text = filter.searchText.toUtf8();
            api.ugcSetSearchText(ugc, handle, text.constData());
        }
    }

    void startDetailsQuery(const SteamApi& api, ISteamUGC* ugc, PendingCalls& pending, const QList<quint64>& ids,
                           bool longDescription, ResultCallback<SteamPage> done)
    {
        std::vector<PublishedFileId_t> fileIds(ids.begin(), ids.end());
        const UGCQueryHandle_t handle =
            api.ugcCreateDetailsQuery(ugc, fileIds.data(), static_cast<uint32>(fileIds.size()));
        setReturnDetails(api, ugc, handle, longDescription);
        startQuery(api, ugc, pending, handle, std::move(done));
    }

    void startAllItemsQuery(const SteamApi& api, ISteamUGC* ugc, PendingCalls& pending, const SteamQuery& query,
                            ResultCallback<SteamPage> done)
    {
        const QByteArray cursor = query.cursor.toUtf8();
        const UGCQueryHandle_t handle =
            query.cursor.isEmpty()
                ? api.ugcCreateAllQuery(ugc, static_cast<EUGCQuery>(query.queryType),
                                        static_cast<EUGCMatchingUGCType>(query.itemType), kWallpaperEngineAppId,
                                        kWallpaperEngineAppId, static_cast<uint32>(query.page))
                : api.ugcCreateAllCursorQuery(ugc, static_cast<EUGCQuery>(query.queryType),
                                              static_cast<EUGCMatchingUGCType>(query.itemType), kWallpaperEngineAppId,
                                              kWallpaperEngineAppId, cursor.constData());
        applyFilter(api, ugc, handle, query.filter);
        setReturnDetails(api, ugc, handle, true);
        api.ugcSetAllowCachedResponse(ugc, handle, kCachedResponseMaxAgeSeconds);
        startQuery(api, ugc, pending, handle, std::move(done));
    }

    SteamResult<QList<SteamItem>> itemsOf(const SteamResult<SteamPage>& page)
    {
        if (!page.ok()) {
            return failedResult<QList<SteamItem>>(page.error);
        }
        return okResult(page.value.items);
    }

    SteamResult<std::optional<SteamItem>> firstItemOf(const SteamResult<SteamPage>& page)
    {
        if (!page.ok()) {
            return failedResult<std::optional<SteamItem>>(page.error);
        }
        if (page.value.items.isEmpty()) {
            return okResult(std::optional<SteamItem> {});
        }
        return okResult(std::optional<SteamItem>(page.value.items.first()));
    }

    template <typename Result>
    void finishEResult(const void* data, bool failed, const ResultCallback<bool>& done)
    {
        if (failed || !data) {
            done(failedResult<bool>(kCallFailedError));
            return;
        }
        const auto result = copyFrom<Result>(data);
        if (result.m_eResult != k_EResultOK) {
            done(failedResult<bool>(
                QStringLiteral("Steam request failed with result %1").arg(static_cast<int>(result.m_eResult))));
            return;
        }
        done(okResult(true));
    }

    void completeApiCall(SteamApi& api, HSteamPipe pipe, PendingCalls& pending,
                         const SteamAPICallCompleted_t& completed)
    {
        const auto found = pending.find(completed.m_hAsyncCall);
        if (found == pending.end()) {
            return;
        }
        PendingCall call = std::move(found->second);
        pending.erase(found);

        std::vector<char> buffer(call.size);
        bool failed = false;
        const bool ok = api.manualDispatchGetApiCallResult(pipe, completed.m_hAsyncCall, buffer.data(),
                                                           static_cast<int>(call.size), call.callback, &failed);
        const void* result = ok ? buffer.data() : nullptr;
        call.handler(result, failed || !ok);
    }

} // namespace

// ============================
// State
// ============================

struct SteamworksAdapter::Impl {
    SteamApi api;
    PendingCalls pending;
    HSteamPipe pipe = 0;
    ISteamUGC* ugc = nullptr;
    bool ready = false;
    QString reason = kNotInitializedError;
};

// ============================
// Main logic
// ============================

SteamworksAdapter::SteamworksAdapter() : m_impl(std::make_unique<Impl>())
{
    // Qt remembers the settings folder on first use; make that happen before HOME can change.
    QSettings().fileName();
}

SteamworksAdapter::~SteamworksAdapter() = default;

bool SteamworksAdapter::initialize(quint32 appId)
{
    Impl& impl = *m_impl;
    if (impl.ready) {
        return true;
    }

    QString error;
    if (!impl.api.load(error)) {
        impl.reason = error;
        return false;
    }

    // steamworks.js sets these before init; the Steam client reads them to pick the app.
    const QByteArray appIdText = QByteArray::number(appId);
    qputenv("SteamAppId", appIdText);
    qputenv("SteamGameId", appIdText);

    SteamErrMsg message {};
    const QString realHome = QString::fromUtf8(qgetenv("HOME"));
    const QString steamHome = findSteamHome(realHome, isSteamProcess);
    if (steamHome != realHome) {
        qCDebug(lcSteam) << "Using Flatpak Steam";
    }
    bool initialized = false;
    {
        ScopedHome scopedHome(steamHome.toUtf8());
        initialized = impl.api.initFlat(&message) == k_ESteamAPIInitResult_OK;
    }
    if (!initialized) {
        impl.reason = QString::fromUtf8(message);
        return false;
    }

    impl.api.manualDispatchInit();
    impl.pipe = impl.api.getPipe();
    impl.ugc = impl.api.ugcAccessor();
    if (!impl.pipe || !impl.ugc) {
        impl.reason = QStringLiteral("Steam client pipe is not available");
        return false;
    }

    impl.ready = true;
    impl.reason.clear();
    return true;
}

QString SteamworksAdapter::unavailableReason() const { return m_impl->reason; }

void SteamworksAdapter::pumpCallbacks()
{
    Impl& impl = *m_impl;
    if (!impl.ready) {
        return;
    }

    impl.api.manualDispatchRunFrame(impl.pipe);
    CallbackMsg_t message {};
    while (impl.api.manualDispatchGetNextCallback(impl.pipe, &message)) {
        if (message.m_iCallback == static_cast<int>(SteamAPICallCompleted_t::k_iCallback)) {
            completeApiCall(impl.api, impl.pipe, impl.pending, copyFrom<SteamAPICallCompleted_t>(message.m_pubParam));
        }
        impl.api.manualDispatchFreeLastCallback(impl.pipe);
    }
}

void SteamworksAdapter::getItems(const QList<quint64>& ids, ResultCallback<QList<SteamItem>> done)
{
    Impl& impl = *m_impl;
    if (!impl.ready) {
        done(failedResult<QList<SteamItem>>(kNotInitializedError));
        return;
    }
    if (ids.isEmpty()) {
        done(okResult(QList<SteamItem> {}));
        return;
    }
    startDetailsQuery(impl.api, impl.ugc, impl.pending, ids, true,
                      [done = std::move(done)](SteamResult<SteamPage> page) { done(itemsOf(page)); });
}

void SteamworksAdapter::getItem(quint64 id, ResultCallback<std::optional<SteamItem>> done)
{
    Impl& impl = *m_impl;
    if (!impl.ready) {
        done(failedResult<std::optional<SteamItem>>(kNotInitializedError));
        return;
    }
    startDetailsQuery(impl.api, impl.ugc, impl.pending, {id}, true,
                      [done = std::move(done)](SteamResult<SteamPage> page) { done(firstItemOf(page)); });
}

void SteamworksAdapter::getAllItems(const SteamQuery& query, ResultCallback<SteamPage> done)
{
    Impl& impl = *m_impl;
    if (!impl.ready) {
        done(failedResult<SteamPage>(kNotInitializedError));
        return;
    }
    startAllItemsQuery(impl.api, impl.ugc, impl.pending, query, std::move(done));
}

void SteamworksAdapter::subscribe(quint64 id, ResultCallback<bool> done)
{
    Impl& impl = *m_impl;
    if (!impl.ready) {
        done(failedResult<bool>(kNotInitializedError));
        return;
    }
    const SteamAPICall_t call = impl.api.ugcSubscribeItem(impl.ugc, id);
    trackCall(impl.pending, call,
              pendingFor<RemoteStorageSubscribePublishedFileResult_t>(
                  [done = std::move(done)](const void* data, bool failed) {
                      finishEResult<RemoteStorageSubscribePublishedFileResult_t>(data, failed, done);
                  }));
}

void SteamworksAdapter::unsubscribe(quint64 id, ResultCallback<bool> done)
{
    Impl& impl = *m_impl;
    if (!impl.ready) {
        done(failedResult<bool>(kNotInitializedError));
        return;
    }
    const SteamAPICall_t call = impl.api.ugcUnsubscribeItem(impl.ugc, id);
    trackCall(impl.pending, call,
              pendingFor<RemoteStorageUnsubscribePublishedFileResult_t>(
                  [done = std::move(done)](const void* data, bool failed) {
                      finishEResult<RemoteStorageUnsubscribePublishedFileResult_t>(data, failed, done);
                  }));
}

bool SteamworksAdapter::downloadItem(quint64 id)
{
    Impl& impl = *m_impl;
    if (!impl.ready || !impl.api.ugcDownloadItem) {
        return false;
    }
    return impl.api.ugcDownloadItem(impl.ugc, id, true);
}

QList<quint64> SteamworksAdapter::subscribedItems() const
{
    const Impl& impl = *m_impl;
    if (!impl.ready) {
        return {};
    }
    const uint32 count = impl.api.ugcGetNumSubscribedItems(impl.ugc, false);
    std::vector<PublishedFileId_t> ids(count);
    const uint32 written = impl.api.ugcGetSubscribedItems(impl.ugc, ids.data(), count, false);
    ids.resize(written);
    return QList<quint64>(ids.begin(), ids.end());
}

quint32 SteamworksAdapter::itemState(quint64 id) const
{
    const Impl& impl = *m_impl;
    if (!impl.ready) {
        return 0;
    }
    return impl.api.ugcGetItemState(impl.ugc, id);
}

std::optional<SteamDownloadInfo> SteamworksAdapter::downloadInfo(quint64 id) const
{
    const Impl& impl = *m_impl;
    if (!impl.ready) {
        return std::nullopt;
    }
    uint64 current = 0;
    uint64 total = 0;
    if (!impl.api.ugcGetItemDownloadInfo(impl.ugc, id, &current, &total)) {
        return std::nullopt;
    }
    return SteamDownloadInfo {current, total};
}

std::optional<SteamInstallInfo> SteamworksAdapter::installInfo(quint64 id) const
{
    const Impl& impl = *m_impl;
    if (!impl.ready) {
        return std::nullopt;
    }
    uint64 sizeOnDisk = 0;
    uint32 timestamp = 0;
    char folder[kInstallFolderBufferSize] {};
    if (!impl.api.ugcGetItemInstallInfo(impl.ugc, id, &sizeOnDisk, folder, sizeof folder, &timestamp)) {
        return std::nullopt;
    }
    return SteamInstallInfo {fixedString(folder, sizeof folder), sizeOnDisk, static_cast<qint64>(timestamp)};
}

} // namespace lwpe_gui::steam
