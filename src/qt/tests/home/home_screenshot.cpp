#include "home_fixture.h"

#include <QGuiApplication>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>

#include <functional>

// ============================
// Config
// ============================

namespace {

constexpr int kWidth = 1200;
constexpr int kHeight = 800;
constexpr int kSettleMs = 900;
constexpr char kDefaultOutput[] = "home.png";
constexpr char kSelectedFolder[] = "local-alpha";

const char kRootQml[] = R"(
import QtQuick
import QtQuick.Window
import Wpe.Features.Home
import Wpe.Theme

Window {
    width: %1
    height: %2
    visible: true
    color: Theme.bgApp

    HomeView {
        anchors.fill: parent
        viewMode: shotViewMode
        i18n: ctxI18n
        settings: ctxSettings
        wallpapers: ctxWallpapers
        library: ctxLibrary
        screens: ctxScreens
        playlists: ctxPlaylists
        themes: ctxThemes
        markup: ctxMarkup
        properties: ctxProps
    }
}
)";

QObject *findObject(QObject *object, const std::function<bool(QObject *)> &predicate) {
    if (predicate(object)) {
        return object;
    }
    for (QObject *child : object->children()) {
        if (QObject *found = findObject(child, predicate)) {
            return found;
        }
    }
    if (auto *item = qobject_cast<QQuickItem *>(object)) {
        for (QQuickItem *child : item->childItems()) {
            if (QObject *found = findObject(child, predicate)) {
                return found;
            }
        }
    }
    return nullptr;
}

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    const QString output = argc > 1 ? QString::fromLocal8Bit(argv[1]) : QString::fromLatin1(kDefaultOutput);
    const int width = argc > 2 ? QString::fromLocal8Bit(argv[2]).toInt() : kWidth;
    const int height = argc > 3 ? QString::fromLocal8Bit(argv[3]).toInt() : kHeight;
    const QString viewMode = argc > 4 ? QString::fromLocal8Bit(argv[4]) : QStringLiteral("grid");

    home_fixture::HomeFixture fixture;
    if (!fixture.load()) {
        return 1;
    }

    QQmlApplicationEngine engine;
    QQmlContext *context = engine.rootContext();
    context->setContextProperty(QStringLiteral("shotViewMode"), viewMode);
    context->setContextProperty(QStringLiteral("ctxI18n"), fixture.i18n());
    context->setContextProperty(QStringLiteral("ctxSettings"), fixture.settings());
    context->setContextProperty(QStringLiteral("ctxWallpapers"), fixture.wallpapers());
    context->setContextProperty(QStringLiteral("ctxLibrary"), fixture.library());
    context->setContextProperty(QStringLiteral("ctxScreens"), fixture.screens());
    context->setContextProperty(QStringLiteral("ctxPlaylists"), fixture.playlists());
    context->setContextProperty(QStringLiteral("ctxThemes"), fixture.themes());
    context->setContextProperty(QStringLiteral("ctxMarkup"), fixture.markup());
    context->setContextProperty(QStringLiteral("ctxProps"), fixture.properties());

    const QString source = QString::fromLatin1(kRootQml).arg(width).arg(height);
    engine.loadData(source.toUtf8(), QUrl(QStringLiteral("file:///home_screenshot/Root.qml")));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    if (!window) {
        return 1;
    }

    QObject *homeView = findObject(window, [](QObject *object) {
        return object->metaObject()->indexOfProperty("previewState") >= 0;
    });
    if (!homeView) {
        return 1;
    }
    homeView->setProperty("selectedFolder", QString::fromLatin1(kSelectedFolder));
    if (QObject *navigation = engine.singletonInstance<QObject *>(QStringLiteral("Wpe.Layout"),
                                                                  QStringLiteral("Navigation"))) {
        navigation->setProperty("sidebarHidden", false);
    }
    QTest::qWait(kSettleMs);
    const QImage frame = window->grabWindow();
    return frame.save(output) ? 0 : 1;
}
