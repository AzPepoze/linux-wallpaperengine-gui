#include "fake_backend.h"
#include "i18n.h"
#include "markup_convert.h"
#include "screen_model.h"
#include "sidebar_properties.h"
#include "sidebar_theme.h"

#include <QGuiApplication>
#include <QImage>
#include <QJsonArray>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QTest>

// ============================
// Config
// ============================

namespace {

constexpr int kWidth = 1200;
constexpr int kHeight = 1400;
constexpr int kSettleMs = 500;
constexpr char kDefaultOutput[] = "sidebar.png";
const QString kLocalId = QStringLiteral("local-alpha");

const char kRootQml[] = R"(
import QtQuick
import QtQuick.Window
import LwpeGui.Features.Sidebar
import LwpeGui.Theme

Window {
    id: shot

    width: %1
    height: %2
    visible: true
    color: Theme.bgApp

    readonly property var tokens: ctxThemes.tokensFor("", false)
    readonly property var workshop: QtObject {
        function stateFor(fileId) {
            return {isSubscribed: false, isDownloaded: false, isDownloading: false, percent: 0}
        }
        function subscribe(fileId) {}
        function unsubscribe(fileId) {}
    }
    readonly property var localWallpaper: ({
        id: "2901582518",
        installDate: 1700000200,
        isWorkshop: true,
        folderPath: "/library/workshop/content/431960/2901582518",
        folderSize: 1572864,
        projectData: {
            title: "Full Scene",
            description: "[b]Bold[/b] description with [url=https://example.com]a link[/url].",
            file: "scene.json",
            version: "4",
            workshopid: "2901582518",
            type: "scene",
            contentrating: "everyone",
            tags: ["Anime", "Night"],
            approved: true
        }
    })

    Rectangle {
        x: 20
        y: 0
        width: 350
        height: shot.height
        radius: 15
        color: shot.tokens.background
        clip: true

        Column {
            x: 10
            y: 10
            width: parent.width - 20
            spacing: 10

            WorkshopActions {
                width: parent.width
                tokens: shot.tokens
                i18n: ctxI18n
                workshop: shot.workshop
                wallpaperId: shot.localWallpaper.id
                isWorkshop: shot.localWallpaper.isWorkshop
                canSubscribe: false
                steamRunning: true
            }

            SidebarContent {
                width: parent.width
                wallpaper: shot.localWallpaper
                tokens: shot.tokens
                i18n: ctxI18n
                markup: ctxMarkup
                properties: ctxProps
            }
        }
    }

}
)";

QJsonObject cannedProperties() {
    return QJsonObject{
        {QStringLiteral("speed"), QJsonObject{{QStringLiteral("type"), QStringLiteral("slider")},
                                              {QStringLiteral("text"), QStringLiteral("Speed")},
                                              {QStringLiteral("value"), 1.0},
                                              {QStringLiteral("min"), 0.0},
                                              {QStringLiteral("max"), 5.0},
                                              {QStringLiteral("step"), 0.5},
                                              {QStringLiteral("order"), 0}}},
        {QStringLiteral("music"),
         QJsonObject{{QStringLiteral("type"), QStringLiteral("combolist")},
                     {QStringLiteral("text"), QStringLiteral("Music")},
                     {QStringLiteral("value"), QStringLiteral("a")},
                     {QStringLiteral("options"),
                      QJsonArray{QJsonObject{{QStringLiteral("label"), QStringLiteral("Shooting Stars")},
                                             {QStringLiteral("value"), QStringLiteral("a")}},
                                 QJsonObject{{QStringLiteral("label"), QStringLiteral("Calm")},
                                             {QStringLiteral("value"), QStringLiteral("b")}}}},
                     {QStringLiteral("order"), 1}}},
        {QStringLiteral("enabled"), QJsonObject{{QStringLiteral("type"), QStringLiteral("bool")},
                                                {QStringLiteral("text"), QStringLiteral("Enabled")},
                                                {QStringLiteral("value"), true},
                                                {QStringLiteral("order"), 2}}},
    };
}

} // namespace

// ============================
// Helpers
// ============================

namespace {

// Answers the screen list requests, so the screen model has one display.
bool answerScreens(FakeBackend &backend, ScreenModel &screens) {
    screens.refresh();
    const QJsonObject screensRequest = backend.nextRequest();
    backend.reply(screensRequest, QJsonObject{{QStringLiteral("success"), true},
                                              {QStringLiteral("screens"), QJsonArray{QStringLiteral("DP-1")}}});
    backend.reply(backend.nextRequest(), QJsonObject{{QStringLiteral("screens"), QJsonArray()}});
    return QTest::qWaitFor([&screens] { return screens.count() == 1; }, fake_backend::kWaitMs);
}

// Answers the property requests the QML sends when its property editor loads.
bool answerProperties(FakeBackend &backend, WallpaperPropertyModel &properties) {
    backend.reply(backend.nextRequest(), QJsonObject{{QStringLiteral("wallpaperProperties"), QJsonObject()}});
    backend.reply(backend.nextRequest(),
                  QJsonObject{{QStringLiteral("success"), true}, {QStringLiteral("properties"), cannedProperties()}});
    return QTest::qWaitFor(
        [&properties] { return !properties.loading() && properties.count() == cannedProperties().size(); },
        fake_backend::kWaitMs);
}

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    const QString output = argc > 1 ? QString::fromLocal8Bit(argv[1]) : QString::fromLatin1(kDefaultOutput);

    FakeBackend backend;
    if (!backend.start()) {
        return 1;
    }
    ScreenModel screens(&backend.client());
    WallpaperPropertyModel properties(&backend.client());
    I18n i18n;
    SidebarThemeProvider themes;
    MarkupConverter markup;
    if (!answerScreens(backend, screens)) {
        return 1;
    }

    QQmlApplicationEngine engine;
    QQmlContext *context = engine.rootContext();
    context->setContextProperty(QStringLiteral("ctxI18n"), &i18n);
    context->setContextProperty(QStringLiteral("ctxScreens"), &screens);
    context->setContextProperty(QStringLiteral("ctxProps"), &properties);
    context->setContextProperty(QStringLiteral("ctxThemes"), &themes);
    context->setContextProperty(QStringLiteral("ctxMarkup"), &markup);

    const QString source = QString::fromLatin1(kRootQml).arg(kWidth).arg(kHeight);
    engine.loadData(source.toUtf8(), QUrl(QStringLiteral("file:///sidebar_screenshot/Root.qml")));
    if (engine.rootObjects().isEmpty() || !answerProperties(backend, properties)) {
        return 1;
    }

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    if (!window) {
        return 1;
    }
    QTest::qWait(kSettleMs);
    const QImage frame = window->grabWindow();
    return frame.save(output) ? 0 : 1;
}
