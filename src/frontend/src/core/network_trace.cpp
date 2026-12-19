#include "network_trace.h"

#include "log_categories.h"

#include <algorithm>

#include <QElapsedTimer>
#include <QNetworkDiskCache>
#include <QNetworkReply>
#include <QStringList>
#include <QUrl>
#include <QVariant>
#include <QtCore/qtenvironmentvariables.h>

#include <memory>

// ============================
// Config
// ============================

namespace {

constexpr char kReplyWord[] = "reply";
constexpr char kAbortedWord[] = "aborted";
constexpr char kEmptyValue[] = "-";
constexpr char kErrorStringKey[] = "error_string";

} // namespace

// ============================
// Types
// ============================

namespace {

struct ReplyWatch {
    QElapsedTimer timer;
    qint64 bytes = 0;
};

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString keyValue(const QString &key, const QString &value) {
    return QStringLiteral("%1=%2").arg(key, value);
}

QString valueOrDash(const QString &value) {
    return value.isEmpty() ? QString::fromLatin1(kEmptyValue) : value;
}

QString numberOrDash(qint64 value) {
    return value < 0 ? QString::fromLatin1(kEmptyValue) : QString::number(value);
}

QString requesterOf(const QNetworkRequest &request) {
    return request.attribute(kRequesterAttribute, QString::fromLatin1(kRequesterImage)).toString();
}

qint64 contentLengthOf(const QNetworkReply *reply) {
    const QVariant header = reply->header(QNetworkRequest::ContentLengthHeader);
    return header.isValid() ? header.toLongLong() : -1;
}

NetworkReplyTrace traceFieldsOf(const QNetworkReply *reply, const QString &requester, const ReplyWatch &watch) {
    NetworkReplyTrace fields;
    fields.requester = requester;
    fields.networkError = static_cast<int>(reply->error());
    fields.aborted = reply->error() == QNetworkReply::OperationCanceledError;
    fields.url = reply->url().toString();
    fields.fromCache = reply->attribute(QNetworkRequest::SourceIsFromCacheAttribute).toBool();
    fields.httpStatus = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    fields.errorString = reply->errorString();
    fields.contentLength = contentLengthOf(reply);
    // cache hits may emit no downloadProgress; the unread body is still in the reply
    fields.bytes = std::max(watch.bytes, reply->bytesAvailable());
    fields.contentType = reply->header(QNetworkRequest::ContentTypeHeader).toString();
    fields.elapsedMs = watch.timer.elapsed();
    return fields;
}

void logReply(const QNetworkReply *reply, const QString &requester, const ReplyWatch &watch) {
    const NetworkReplyTrace fields = traceFieldsOf(reply, requester, watch);
    qCDebug(lcNetwork).noquote() << formatReplyTraceLine(fields);
}

void watchReply(QNetworkReply *reply, const QString &requester) {
    auto watch = std::make_shared<ReplyWatch>();
    watch->timer.start();
    QObject::connect(reply, &QNetworkReply::downloadProgress, reply, [watch](qint64 received, qint64) {
        watch->bytes = received;
    });
    QObject::connect(reply, &QNetworkReply::finished, reply, [watch, reply, requester] {
        logReply(reply, requester, *watch);
    });
}

} // namespace

// ============================
// Main logic
// ============================

bool imageTraceEnabled() {
    return qEnvironmentVariable(kTraceImagesEnv) == QLatin1StringView(kTraceOnValue);
}

QString formatReplyTraceLine(const NetworkReplyTrace &fields) {
    QStringList parts{fields.requester, QString::fromLatin1(kReplyWord)};
    if (fields.aborted) {
        parts << QString::fromLatin1(kAbortedWord);
        parts << keyValue(QStringLiteral("url"), fields.url);
        parts << keyValue(QStringLiteral("bytes"), QString::number(fields.bytes));
        parts << keyValue(QStringLiteral("ms"), QString::number(fields.elapsedMs));
        return parts.join(QLatin1Char(' '));
    }
    parts << keyValue(QStringLiteral("url"), fields.url);
    parts << keyValue(QStringLiteral("from_cache"), fields.fromCache ? QStringLiteral("1") : QStringLiteral("0"));
    parts << keyValue(QStringLiteral("http"), QString::number(fields.httpStatus));
    parts << keyValue(QStringLiteral("error"), QString::number(fields.networkError));
    if (fields.networkError != 0) {
        parts << keyValue(QString::fromLatin1(kErrorStringKey), QStringLiteral("\"%1\"").arg(fields.errorString));
    }
    parts << keyValue(QStringLiteral("content_length"), numberOrDash(fields.contentLength));
    parts << keyValue(QStringLiteral("bytes"), QString::number(fields.bytes));
    parts << keyValue(QStringLiteral("content_type"), valueOrDash(fields.contentType));
    parts << keyValue(QStringLiteral("ms"), QString::number(fields.elapsedMs));
    return parts.join(QLatin1Char(' '));
}

void traceDiskCache(const QNetworkDiskCache *cache) {
    qCDebug(lcNetwork).noquote() << "image cache dir=" << cache->cacheDirectory()
                                 << "size=" << cache->cacheSize();
}

QNetworkReply *TraceNetworkAccessManager::createRequest(Operation operation, const QNetworkRequest &request,
                                                        QIODevice *outgoingData) {
    QNetworkReply *reply = QNetworkAccessManager::createRequest(operation, request, outgoingData);
    watchReply(reply, requesterOf(request));
    return reply;
}
