#pragma once

#include <QNetworkAccessManager>
#include <QNetworkRequest>
#include <QString>

class QNetworkDiskCache;

// ============================
// Config
// ============================

constexpr char kTraceImagesEnv[] = "LWPE_GUI_TRACE_IMAGES";
constexpr char kTraceOnValue[] = "1";
constexpr char kRequesterImage[] = "image";
constexpr char kRequesterPreview[] = "preview";
constexpr auto kRequesterAttribute = static_cast<QNetworkRequest::Attribute>(QNetworkRequest::User + 1);
constexpr char kReplyWord[] = "reply";
constexpr char kAbortedWord[] = "aborted";
constexpr char kEmptyValue[] = "-";
constexpr char kUrlKey[] = "url";
constexpr char kFromCacheKey[] = "from_cache";
constexpr char kHttpKey[] = "http";
constexpr char kErrorKey[] = "error";
constexpr char kErrorStringKey[] = "error_string";
constexpr char kContentLengthKey[] = "content_length";
constexpr char kBytesKey[] = "bytes";
constexpr char kContentTypeKey[] = "content_type";
constexpr char kMsKey[] = "ms";

// ============================
// Types
// ============================

struct NetworkReplyTrace {
    QString requester;
    bool aborted = false;
    QString url;
    bool fromCache = false;
    int httpStatus = 0;
    int networkError = 0;
    QString errorString;
    qint64 contentLength = -1;
    qint64 bytes = 0;
    QString contentType;
    qint64 elapsedMs = 0;
};

// ============================
// Main logic
// ============================

bool imageTraceEnabled();
QString formatReplyTraceLine(const NetworkReplyTrace &fields);
void traceDiskCache(const QNetworkDiskCache *cache);

class TraceNetworkAccessManager : public QNetworkAccessManager {
    using QNetworkAccessManager::QNetworkAccessManager;

  protected:
    QNetworkReply *createRequest(Operation operation, const QNetworkRequest &request,
                                 QIODevice *outgoingData = nullptr) override;
};
