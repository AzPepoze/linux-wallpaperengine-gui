#include "SteamApi.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QStringList>
#include <QtGlobal>

namespace wpe::steam {

// ============================
// Config
// ============================

namespace {

    const char* const kLibraryName = "libsteam_api.so";
    const char* const kLibraryPathEnv = "LWEG_STEAM_API_PATH";
    const char* const kDevLibraryRelativePath = "node_modules/steamworks.js/dist/linux64/libsteam_api.so";
    const int kMaxParentLevels = 8;
    const char* const kNotFoundReason = "libsteam_api.so not found next to the app, in LWEG_STEAM_API_PATH or in node_modules/steamworks.js";

    // ============================
    // Helpers
    // ============================

    QStringList candidateLibraryPaths()
    {
        QStringList candidates;
        const QString appDir = QCoreApplication::instance() ? QCoreApplication::applicationDirPath() : QString();
        if (!appDir.isEmpty()) {
            candidates << QDir(appDir).filePath(QString::fromLatin1(kLibraryName));
        }

        const QString envPath = qEnvironmentVariable(kLibraryPathEnv);
        if (!envPath.isEmpty()) {
            const bool isDirectory = QFileInfo(envPath).isDir();
            candidates << (isDirectory ? QDir(envPath).filePath(QString::fromLatin1(kLibraryName)) : envPath);
        }

        QDir dir = appDir.isEmpty() ? QDir::current() : QDir(appDir);
        for (int level = 0; level <= kMaxParentLevels; ++level) {
            candidates << dir.filePath(QString::fromLatin1(kDevLibraryRelativePath));
            if (!dir.cdUp()) {
                break;
            }
        }
        return candidates;
    }

    QString findLibrary()
    {
        for (const QString& candidate : candidateLibraryPaths()) {
            const QFileInfo info(candidate);
            if (info.isFile()) {
                return info.absoluteFilePath();
            }
        }
        return { };
    }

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

} // namespace

// ============================
// Main logic
// ============================

bool SteamApi::load(QString& error)
{
    const QString path = findLibrary();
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
        && resolveSymbol(m_library, "SteamAPI_ManualDispatch_FreeLastCallback", manualDispatchFreeLastCallback, error)
        && resolveSymbol(m_library, "SteamAPI_ManualDispatch_GetAPICallResult", manualDispatchGetApiCallResult, error)
        && resolveSymbol(m_library, "SteamAPI_SteamUGC_v020", ugcAccessor, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_CreateQueryAllUGCRequestPage", ugcCreateAllQuery, error)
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
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetReturnAdditionalPreviews", ugcSetReturnAdditionalPreviews, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetReturnLongDescription", ugcSetReturnLongDescription, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetMatchAnyTag", ugcSetMatchAnyTag, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetSearchText", ugcSetSearchText, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SetAllowCachedResponse", ugcSetAllowCachedResponse, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_SubscribeItem", ugcSubscribeItem, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_UnsubscribeItem", ugcUnsubscribeItem, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetNumSubscribedItems", ugcGetNumSubscribedItems, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetSubscribedItems", ugcGetSubscribedItems, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetItemState", ugcGetItemState, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetItemDownloadInfo", ugcGetItemDownloadInfo, error)
        && resolveSymbol(m_library, "SteamAPI_ISteamUGC_GetItemInstallInfo", ugcGetItemInstallInfo, error);
}

} // namespace wpe::steam
