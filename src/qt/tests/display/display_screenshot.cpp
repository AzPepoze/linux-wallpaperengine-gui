#include "qml_fixture.h"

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
constexpr int kHeight = 420;
constexpr int kSettleMs = 500;
constexpr char kDefaultOutput[] = "display.png";

const char kRootQml[] = R"(
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Wpe.Theme
import Wpe.Features.Display

Window {
    width: %1
    height: %2
    visible: true
    color: Theme.bgApp

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        DisplayBar {
            Layout.fillWidth: true
            i18n: ctxI18n
            screens: ctxScreens
            wallpaperId: "local-alpha"
        }

        DisplayManager {
            Layout.fillWidth: true
            i18n: ctxI18n
            screens: ctxScreens
            wallpapers: ctxWallpapers
            activeId: "local-alpha"
        }
    }
}
)";

} // namespace

// ============================
// Helpers
// ============================

namespace {

void answerTwoScreens(FakeBackend &backend, ScreenModel &screens) {
    screens.refresh();
    const QJsonObject list = backend.nextRequest();
    backend.reply(list, QJsonObject{{QStringLiteral("success"), true},
                                    {QStringLiteral("screens"),
                                     QJsonArray{QStringLiteral("DP-1"), QStringLiteral("HDMI-1")}}});
    const QJsonObject config = backend.nextRequest();
    backend.reply(config, QJsonObject{{QStringLiteral("success"), true},
                                      {QStringLiteral("cloneMode"), false},
                                      {QStringLiteral("spanMode"), false},
                                      {QStringLiteral("screens"),
                                       QJsonArray{QJsonObject{{QStringLiteral("name"), QStringLiteral("DP-1")},
                                                              {QStringLiteral("wallpaper"),
                                                               QStringLiteral("local-alpha")}}}}});
}

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    const QString output = argc > 1 ? QString::fromLocal8Bit(argv[1]) : QString::fromLatin1(kDefaultOutput);

    QmlFixture fixture;
    if (!fixture.load()) {
        return 1;
    }
    answerTwoScreens(fixture.backend(), *fixture.screens());
    QTest::qWait(kSettleMs);

    QQmlApplicationEngine engine;
    QQmlContext *context = engine.rootContext();
    context->setContextProperty(QStringLiteral("ctxI18n"), fixture.i18n());
    context->setContextProperty(QStringLiteral("ctxSettings"), fixture.settings());
    context->setContextProperty(QStringLiteral("ctxWallpapers"), fixture.wallpapers());
    context->setContextProperty(QStringLiteral("ctxScreens"), fixture.screens());

    const QString source = QString::fromLatin1(kRootQml).arg(kWidth).arg(kHeight);
    engine.loadData(source.toUtf8(), QUrl(QStringLiteral("file:///display_screenshot/Root.qml")));
    if (engine.rootObjects().isEmpty()) {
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
