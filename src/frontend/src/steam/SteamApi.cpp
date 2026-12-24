#include "SteamApi.h"

#include "../core/env_fallback.h"
#include "SteamLibraryLookup.h"

#include <QCoreApplication>
#include <QDir>
#include <QtGlobal>

namespace lwpe_gui::steam {

// ============================
// Config
// ============================

namespace {

    const char* const kLibraryPathEnv = "LWPE_GUI_STEAM_API_PATH";
    const char* const kLegacyLibraryPathEnv = "LWEG_STEAM_API_PATH";
    const char* const kNotFoundReason =
        "libsteam_api.so not found next to the app, in LWPE_GUI_STEAM_API_PATH or in build/third_party/steamworks";
    const char* const kUgcAccessorPrefix = "SteamAPI_SteamUGC_v";
    const int kInterfaceVersionDigits = 3;

    // ============================
    // Helpers
    // ============================

    template <typename Fn>
    bool resolveSymbol(QLibrary& library, const char* name, Fn& target, QString& error)
    {
        const QFunctionPointer symbol = library.resolve(name);
        if (!symbol) {
            error = QStringLiteral("Steam API symbol missing: %1").arg(QString::fromLatin1(name));
            return false;
        }
        target = reinterpret_cast<Fn>(symbol);
        return true;
    }

    // The accessor is versioned; take the version from the headers so it always matches the library fetched with them.
    QByteArray ugcAccessorName()
    {
        const QByteArray version(STEAMUGC_INTERFACE_VERSION);
        return QByteArray(kUgcAccessorPrefix) + version.right(kInterfaceVersionDigits);
    }

} // namespace

// ============================
// Main logic
// ============================

bool SteamApi::load(QString& error)
{
    const QString appDir = QCoreApplication::instance() ? QCoreApplication::applicationDirPath() : QString();
    const QString envPath = envWithLegacyFallback(kLibraryPathEnv, kLegacyLibraryPathEnv);
    const QString path = findSteamLibrary(appDir, QDir::currentPath(), envPath);
    if (path.isEmpty()) {
        error = QString::fromLatin1(kNotFoundReason);
        return false;
    }

    m_library.setFileName(path);
    if (!m_library.load()) {
        error = QStringLiteral("Cannot load libsteam_api.so: %1").arg(m_library.errorString());
        return false;
    }

    return resolveSymbols(error);
}

bool SteamApi::resolveSymbols(QString& error)
{
    return resolveSymbol(m_library, "SteamAPI_InitFlat", initFlat, error)
           && resolveSymbol(m_library, "SteamAPI_GetHSteamPipe", getPipe, error)
           && resolveSymbol(m_library, "SteamAPI_ManualDispatch_Init", manualDispatchInit, error)
           && resolveSymbol(m_library, "SteamAPI_ManualDispatch_RunFrame", manualDispatchRunFrame, error)
           && resolveSymbol(m_library, "SteamAPI_ManualDispatch_GetNextCallback", manualDispatchGetNextCallback, error)
           && resolveSymbol(m_library, "SteamAPI_ManualDispatch_FreeLastCallback", manualDispatchFreeLastCallback,
                            error)
           && resolveSymbol(m_library, "SteamAPI_ManualDispatch_GetAPICallResult", manualDispatchGetApiCallResult,
                            error)
           && resolveSymbol(m_library, ugcAccessorName().constData(), ugcAccessor, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_CreateQueryAllUGCRequestPage", ugcCreateAllQuery, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_CreateQueryAllUGCRequestCursor", ugcCreateAllCursorQuery,
                            error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_CreateQueryUGCDetailsRequest", ugcCreateDetailsQuery, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SendQueryUGCRequest", ugcSendQuery, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetQueryUGCResult", ugcGetQueryResult, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetQueryUGCNumTags", ugcGetQueryNumTags, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetQueryUGCTag", ugcGetQueryTag, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetQueryUGCPreviewURL", ugcGetQueryPreviewUrl, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetQueryUGCStatistic", ugcGetQueryStatistic, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_ReleaseQueryUGCRequest", ugcReleaseQuery, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_AddRequiredTag", ugcAddRequiredTag, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_AddExcludedTag", ugcAddExcludedTag, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetReturnMetadata", ugcSetReturnMetadata, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetReturnAdditionalPreviews", ugcSetReturnAdditionalPreviews,
                            error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetReturnLongDescription", ugcSetReturnLongDescription,
                            error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetMatchAnyTag", ugcSetMatchAnyTag, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetSearchText", ugcSetSearchText, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetAllowCachedResponse", ugcSetAllowCachedResponse, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SubscribeItem", ugcSubscribeItem, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_DownloadItem", ugcDownloadItem, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_UnsubscribeItem", ugcUnsubscribeItem, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetNumSubscribedItems", ugcGetNumSubscribedItems, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetSubscribedItems", ugcGetSubscribedItems, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetItemState", ugcGetItemState, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetItemDownloadInfo", ugcGetItemDownloadInfo, error)
           && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetItemInstallInfo", ugcGetItemInstallInfo, error);
}

} // namespace lwpe_gui::steam
