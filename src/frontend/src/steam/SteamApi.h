#pragma once

// Private to the Steam module: includes the Valve headers. Nothing from them is linked.
#include <steam/steam_api_flat.h>

#include <QLibrary>
#include <QString>

namespace lwpe_gui::steam {

using SteamUgcAccessor = ISteamUGC* (*)();

// Runtime loader for libsteam_api.so. Every symbol is resolved with QLibrary.
class SteamApi
{
public:
    // Searches for the library and resolves all symbols. On failure, error says why.
    bool load(QString& error);

    decltype(&SteamAPI_InitFlat) initFlat = nullptr;
    decltype(&SteamAPI_GetHSteamPipe) getPipe = nullptr;
    decltype(&SteamAPI_ManualDispatch_Init) manualDispatchInit = nullptr;
    decltype(&SteamAPI_ManualDispatch_RunFrame) manualDispatchRunFrame = nullptr;
    decltype(&SteamAPI_ManualDispatch_GetNextCallback) manualDispatchGetNextCallback = nullptr;
    decltype(&SteamAPI_ManualDispatch_FreeLastCallback) manualDispatchFreeLastCallback = nullptr;
    decltype(&SteamAPI_ManualDispatch_GetAPICallResult) manualDispatchGetApiCallResult = nullptr;
    SteamUgcAccessor ugcAccessor = nullptr;

    decltype(&SteamAPI_ISteamUGC_CreateQueryAllUGCRequestPage) ugcCreateAllQuery = nullptr;
    decltype(&SteamAPI_ISteamUGC_CreateQueryAllUGCRequestCursor) ugcCreateAllCursorQuery = nullptr;
    decltype(&SteamAPI_ISteamUGC_CreateQueryUGCDetailsRequest) ugcCreateDetailsQuery = nullptr;
    decltype(&SteamAPI_ISteamUGC_SendQueryUGCRequest) ugcSendQuery = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetQueryUGCResult) ugcGetQueryResult = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetQueryUGCNumTags) ugcGetQueryNumTags = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetQueryUGCTag) ugcGetQueryTag = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetQueryUGCPreviewURL) ugcGetQueryPreviewUrl = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetQueryUGCStatistic) ugcGetQueryStatistic = nullptr;
    decltype(&SteamAPI_ISteamUGC_ReleaseQueryUGCRequest) ugcReleaseQuery = nullptr;
    decltype(&SteamAPI_ISteamUGC_AddRequiredTag) ugcAddRequiredTag = nullptr;
    decltype(&SteamAPI_ISteamUGC_AddExcludedTag) ugcAddExcludedTag = nullptr;
    decltype(&SteamAPI_ISteamUGC_SetReturnMetadata) ugcSetReturnMetadata = nullptr;
    decltype(&SteamAPI_ISteamUGC_SetReturnAdditionalPreviews) ugcSetReturnAdditionalPreviews = nullptr;
    decltype(&SteamAPI_ISteamUGC_SetReturnLongDescription) ugcSetReturnLongDescription = nullptr;
    decltype(&SteamAPI_ISteamUGC_SetMatchAnyTag) ugcSetMatchAnyTag = nullptr;
    decltype(&SteamAPI_ISteamUGC_SetSearchText) ugcSetSearchText = nullptr;
    decltype(&SteamAPI_ISteamUGC_SetAllowCachedResponse) ugcSetAllowCachedResponse = nullptr;
    decltype(&SteamAPI_ISteamUGC_SubscribeItem) ugcSubscribeItem = nullptr;
    decltype(&SteamAPI_ISteamUGC_DownloadItem) ugcDownloadItem = nullptr;
    decltype(&SteamAPI_ISteamUGC_UnsubscribeItem) ugcUnsubscribeItem = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetNumSubscribedItems) ugcGetNumSubscribedItems = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetSubscribedItems) ugcGetSubscribedItems = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetItemState) ugcGetItemState = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetItemDownloadInfo) ugcGetItemDownloadInfo = nullptr;
    decltype(&SteamAPI_ISteamUGC_GetItemInstallInfo) ugcGetItemInstallInfo = nullptr;

private:
    bool resolveSymbols(QString& error);

    QLibrary m_library;
};

} // namespace lwpe_gui::steam
