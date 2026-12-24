#include "backend_client.h"
#include "log_categories.h"
#include "log_model.h"
#include "logger.h"

#include <QAbstractItemModel>
#include <QJsonObject>
#include <QSettings>
#include <QTemporaryDir>
#include <QTest>
#include <QTextBlock>
#include <QTextBlockFormat>
#include <QTextDocument>

#include <memory>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

const QString kNeedle = QStringLiteral("needle");
const QString kMissingSocket = QStringLiteral("/nonexistent/lwpe-gui-logs-test.sock");

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString rawAt(const QAbstractItemModel &model, int row) {
    return model.index(row, 0).data(LogModel::RawRole).toString();
}

void appendLines(LogModel &model, LogSource source, int count, const QString &prefix) {
    for (int line = 0; line < count; ++line) {
        model.appendText(source, prefix + QString::number(line));
    }
}

} // namespace

// ============================
// Tests
// ============================

class TstLogModel : public QObject {
    Q_OBJECT

  private slots:
    void initTestCase() {
        m_settingsDir = std::make_unique<QTemporaryDir>();
        QVERIFY(m_settingsDir->isValid());
        QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, m_settingsDir->path());
    }

    void ringBufferDropsOldestAtLimit() {
        LogModel model;
        appendLines(model, LogSource::Backend, kLogMaxLinesPerSource + 1, QStringLiteral("line "));

        QCOMPARE(model.rowCount(), kLogMaxLinesPerSource);
        QCOMPARE(model.backendCount(), kLogMaxLinesPerSource);
        QVERIFY(rawAt(model, 0).endsWith(QStringLiteral("line 1")));
        QVERIFY(rawAt(model, kLogMaxLinesPerSource - 1).endsWith(QStringLiteral("line 5000")));
    }

    void ringBufferIsPerSource() {
        LogModel model;
        appendLines(model, LogSource::Frontend, 2, QStringLiteral("ui "));
        appendLines(model, LogSource::Wallpaper, kLogMaxLinesPerSource, QStringLiteral("wp "));

        QCOMPARE(model.frontendCount(), 2);
        QCOMPARE(model.wallpaperCount(), kLogMaxLinesPerSource);
        QCOMPARE(model.rowCount(), kLogMaxLinesPerSource + 2);
    }

    void filterBySearchText() {
        LogModel model;
        model.appendText(LogSource::Backend, QStringLiteral("plain line"));
        model.appendText(LogSource::Backend, QStringLiteral("has NEEDLE inside"));
        LogFilterModel filter(&model);

        filter.setSearchText(kNeedle);
        QCOMPARE(filter.count(), 1);
        QVERIFY(rawAt(filter, 0).contains(QStringLiteral("NEEDLE")));

        filter.setSearchText(QString());
        QCOMPARE(filter.count(), 2);
    }

    void filterBySource() {
        LogModel model;
        model.appendText(LogSource::Backend, QStringLiteral("b"));
        model.appendText(LogSource::Frontend, QStringLiteral("f"));
        model.appendText(LogSource::Wallpaper, QStringLiteral("w"));
        LogFilterModel filter(&model);

        filter.setShowFrontend(false);
        QCOMPARE(filter.count(), 2);
        QCOMPARE(filter.frontendCount(), 1);
        filter.setShowBackend(false);
        filter.setShowWallpaper(false);
        QCOMPARE(filter.count(), 0);
    }

    void filterByLevel() {
        LogModel model;
        model.appendText(LogSource::Backend, QStringLiteral("all good"));
        model.appendText(LogSource::Backend, QStringLiteral("Failed to load"));
        LogFilterModel filter(&model);

        filter.setLevelFilter(QStringLiteral("error"));
        QCOMPARE(filter.count(), 1);
        QCOMPARE(filter.index(0, 0).data(LogModel::LevelRole).toString(), QStringLiteral("error"));
    }

    void backendEventAppendsToRightSource() {
        BackendClient client(kMissingSocket);
        LogModel model(&client);

        emit client.backendEvent(QStringLiteral("log"), QJsonObject{{QStringLiteral("type"), QStringLiteral("wallpaper")},
                                                             {QStringLiteral("message"), QStringLiteral("hi")}});
        QCOMPARE(model.wallpaperCount(), 1);
        QVERIFY(rawAt(model, 0).endsWith(QStringLiteral("[Wallpaper] hi")));

        emit client.backendEvent(QStringLiteral("log"), QJsonObject{{QStringLiteral("type"), QStringLiteral("backend")},
                                                             {QStringLiteral("message"), QStringLiteral("up")}});
        QCOMPARE(model.backendCount(), 1);
        QVERIFY(rawAt(model, 1).endsWith(QStringLiteral("[Backend] up")));

        emit client.backendEvent(QStringLiteral("log"), QJsonObject{{QStringLiteral("type"), QStringLiteral("error")},
                                                             {QStringLiteral("message"), QStringLiteral("bad")}});
        QCOMPARE(model.backendCount(), 2);
        QVERIFY(rawAt(model, 2).endsWith(QStringLiteral("[Backend] ERROR: bad")));
        QCOMPARE(model.index(2, 0).data(LogModel::CategoryRole).toString(), QStringLiteral("Backend"));
        QCOMPARE(model.index(2, 0).data(LogModel::LevelRole).toString(), QStringLiteral("error"));

        emit client.backendEvent(QStringLiteral("log"), QJsonObject{{QStringLiteral("type"), QStringLiteral("warn")},
                                                             {QStringLiteral("message"), QStringLiteral("careful")}});
        QCOMPARE(model.backendCount(), 3);
        QCOMPARE(model.index(3, 0).data(LogModel::CategoryRole).toString(), QStringLiteral("Backend"));
        QCOMPARE(model.index(3, 0).data(LogModel::LevelRole).toString(), QStringLiteral("warning"));
        QVERIFY(rawAt(model, 3).endsWith(QStringLiteral("[Backend] WARNING: careful")));
    }

    void backendEventCarriesCategoryAndLevel() {
        BackendClient client(kMissingSocket);
        LogModel model(&client);

        emit client.backendEvent(QStringLiteral("log"), QJsonObject{{QStringLiteral("type"), QStringLiteral("backend")},
                                                             {QStringLiteral("category"), QStringLiteral("Steam")},
                                                             {QStringLiteral("level"), QStringLiteral("warning")},
                                                             {QStringLiteral("message"), QStringLiteral("slow")}});
        QCOMPARE(model.backendCount(), 1);
        QCOMPARE(model.index(0, 0).data(LogModel::CategoryRole).toString(), QStringLiteral("Steam"));
        QCOMPARE(model.index(0, 0).data(LogModel::LevelRole).toString(), QStringLiteral("warning"));
        QCOMPARE(model.index(0, 0).data(LogModel::MessageRole).toString(), QStringLiteral("slow"));
    }

    void everyEntryHasCategory() {
        LogModel model;
        model.appendText(LogSource::Backend, QStringLiteral("plain backend line"));
        model.appendText(LogSource::Frontend, QStringLiteral("WARNING: ui line"));
        model.appendText(LogSource::Wallpaper, QStringLiteral("ERROR: wallpaper line"));

        QCOMPARE(model.index(0, 0).data(LogModel::CategoryRole).toString(), QStringLiteral("Backend"));
        QCOMPARE(model.index(1, 0).data(LogModel::CategoryRole).toString(), QStringLiteral("Frontend"));
        QCOMPARE(model.index(1, 0).data(LogModel::LevelRole).toString(), QStringLiteral("warning"));
        QCOMPARE(model.index(2, 0).data(LogModel::CategoryRole).toString(), QStringLiteral("Wallpaper"));
        QCOMPARE(model.index(2, 0).data(LogModel::LevelRole).toString(), QStringLiteral("error"));
    }

    void backendEventIgnoresOtherMethods() {
        BackendClient client(kMissingSocket);
        LogModel model(&client);

        emit client.backendEvent(QStringLiteral("status"), QJsonObject{{QStringLiteral("type"), QStringLiteral("log")}});
        QCOMPARE(model.rowCount(), 0);
    }

    void frontendSinkReceivesQtMessages() {
        Logger::install();
        LogModel model;

        qCritical("sink check");

        QCOMPARE(model.frontendCount(), 1);
        QCOMPARE(model.index(0, 0).data(LogModel::LevelRole).toString(), QStringLiteral("error"));
        QCOMPARE(model.index(0, 0).data(LogModel::CategoryRole).toString(), QStringLiteral("Default"));
        QVERIFY(rawAt(model, 0).endsWith(QStringLiteral("ERROR: sink check")));
    }

    void frontendSinkKeepsQtCategory() {
        Logger::install();
        LogModel model;
        model.clearAll();

        qCWarning(lcWallpaper) << "categorised sink check";

        QCOMPARE(model.frontendCount(), 1);
        QCOMPARE(model.index(0, 0).data(LogModel::CategoryRole).toString(), QStringLiteral("Wallpaper"));
        QCOMPARE(model.index(0, 0).data(LogModel::LevelRole).toString(), QStringLiteral("warning"));
        QVERIFY(rawAt(model, 0).endsWith(QStringLiteral("WARNING: categorised sink check")));
    }

    void wrapTextIsPersisted() {
        LogModel model;
        LogFilterModel first(&model);
        QVERIFY(first.wrapText());

        first.setWrapText(false);
        LogFilterModel second(&model);
        QVERIFY(!second.wrapText());

        second.setWrapText(true);
    }

    void selectedTextSpansRows() {
        LogModel model;
        model.appendText(LogSource::Backend, QStringLiteral("alpha"));
        model.appendText(LogSource::Backend, QStringLiteral("bravo"));
        model.appendText(LogSource::Backend, QStringLiteral("charlie"));
        LogFilterModel filter(&model);

        QCOMPARE(filter.selectedText(0, 2, 2, 4), QStringLiteral("pha\nbravo\nchar"));
        QCOMPARE(filter.selectedText(1, 1, 1, 4), QStringLiteral("rav"));
        QCOMPARE(filter.selectedText(2, 4, 0, 2), QStringLiteral("pha\nbravo\nchar"));
        QCOMPARE(filter.selectedText(-3, 0, 9, 3), QStringLiteral("alpha\nbravo\ncha"));
        QCOMPARE(filter.selectedText(1, 3, 1, 3), QString());
    }

    void lineHeightWrapperKeepsPlainText() {
        const QString message = QStringLiteral("wrapped line<with>&markup");
        QTextDocument document;
        document.setHtml(QStringLiteral("<div style=\"line-height:150%\">") + message.toHtmlEscaped()
                         + QStringLiteral("</div>"));

        QCOMPARE(document.toPlainText(), message);
        const QTextBlockFormat format = document.firstBlock().blockFormat();
        QCOMPARE(format.lineHeightType(), QTextBlockFormat::ProportionalHeight);
        QCOMPARE(format.lineHeight(), 150.0);
    }

    void selectedTextKeepsMarkupCharactersLiteral() {
        LogModel model;
        model.appendText(LogSource::Backend, QStringLiteral("a<b>&c"));
        LogFilterModel filter(&model);

        QCOMPARE(filter.selectedText(0, 0, 0, 6), QStringLiteral("a<b>&c"));
        QCOMPARE(filter.selectedText(0, 1, 0, 4), QStringLiteral("<b>"));
    }

    void selectedTextKeepsAnsiAndMarkupLiteral() {
        const QString shown = QStringLiteral("\u001b[31mError\u001b[0m <b>bold</b> & tab end ");
        LogModel model;
        model.appendText(LogSource::Backend, QStringLiteral("\u001b[31mError\u001b[0m <b>bold</b> & tab\tend  "));
        LogFilterModel filter(&model);

        QCOMPARE(filter.selectedText(0, 0, 0, shown.length()), shown);
        const int boldStart = shown.indexOf(QStringLiteral("<b>"));
        QCOMPARE(filter.selectedText(0, boldStart, 0, boldStart + 3), QStringLiteral("<b>"));
    }

    void clearAllEmptiesEverySource() {
        LogModel model;
        model.appendText(LogSource::Backend, QStringLiteral("a"));
        model.appendText(LogSource::Frontend, QStringLiteral("b"));
        model.clearAll();

        QCOMPARE(model.rowCount(), 0);
        QCOMPARE(model.backendCount(), 0);
        QCOMPARE(model.frontendCount(), 0);
    }

  private:
    std::unique_ptr<QTemporaryDir> m_settingsDir;
};

LWPE_GUI_REGISTER_TEST(TstLogModel)
#include "tst_log_model.moc"
