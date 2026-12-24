#include "network_trace.h"

#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const QString kUrl = QStringLiteral("https://example.test/a.gif");

} // namespace

// ============================
// Tests
// ============================

class TstNetworkTrace : public QObject {
    Q_OBJECT

  private slots:
    void finishedImageReplyLine();
    void abortedReplyLine();
    void failedReplyLineCarriesErrorText();
};

void TstNetworkTrace::finishedImageReplyLine() {
    NetworkReplyTrace fields;
    fields.requester = QStringLiteral("image");
    fields.url = kUrl;
    fields.fromCache = true;
    fields.httpStatus = 200;
    fields.contentLength = 1234;
    fields.bytes = 1234;
    fields.contentType = QStringLiteral("image/gif");
    fields.elapsedMs = 15;
    QCOMPARE(formatReplyTraceLine(fields),
             QStringLiteral("image reply url=https://example.test/a.gif from_cache=1 http=200 error=0 "
                            "content_length=1234 bytes=1234 content_type=image/gif ms=15"));
}

void TstNetworkTrace::abortedReplyLine() {
    NetworkReplyTrace fields;
    fields.requester = QStringLiteral("preview");
    fields.aborted = true;
    fields.url = kUrl;
    fields.bytes = 512;
    fields.elapsedMs = 40;
    QCOMPARE(formatReplyTraceLine(fields),
             QStringLiteral("preview reply aborted url=https://example.test/a.gif bytes=512 ms=40"));
}

void TstNetworkTrace::failedReplyLineCarriesErrorText() {
    NetworkReplyTrace fields;
    fields.requester = QStringLiteral("image");
    fields.url = kUrl;
    fields.networkError = 3;
    fields.errorString = QStringLiteral("Host not found");
    fields.elapsedMs = 7;
    QCOMPARE(formatReplyTraceLine(fields),
             QStringLiteral("image reply url=https://example.test/a.gif from_cache=0 http=0 error=3 "
                            "error_string=\"Host not found\" content_length=- bytes=0 content_type=- ms=7"));
}

LWPE_GUI_REGISTER_TEST(TstNetworkTrace)

#include "tst_network_trace.moc"
