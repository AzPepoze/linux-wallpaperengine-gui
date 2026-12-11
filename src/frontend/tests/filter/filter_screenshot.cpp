#include "filter_env.h"
#include "home_fixture.h"

#include <QGuiApplication>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QTest>

// ============================
// Config
// ============================

namespace {

constexpr int kWidth = 1200;
constexpr int kHeight = 800;
constexpr int kSettleMs = 500;
constexpr char kDefaultOutput[] = "filter.png";

const char kRootQml[] = R"(
import QtQuick
import QtQuick.Window
import LwpeGui.Features.Filter
import LwpeGui.Theme

Window {
    width: %1
    height: %2
    visible: true
    color: Theme.bgApp

    FilterPanel {
        height: parent.height
        filterModel: ctxLibrary
        i18n: ctxI18n
    }
}
)";

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    const QString output = argc > 1 ? QString::fromLocal8Bit(argv[1]) : QString::fromLatin1(kDefaultOutput);

    filter_env::isolateSettings();
    filter_env::registerAppModule();

    home_fixture::HomeFixture fixture;
    if (!fixture.load()) {
        return 1;
    }

    QQmlApplicationEngine engine;
    QQmlContext *context = engine.rootContext();
    context->setContextProperty(QStringLiteral("ctxI18n"), fixture.i18n());
    context->setContextProperty(QStringLiteral("ctxLibrary"), fixture.library());

    const QString source = QString::fromLatin1(kRootQml).arg(kWidth).arg(kHeight);
    engine.loadData(source.toUtf8(), QUrl(QStringLiteral("file:///filter_screenshot/Root.qml")));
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
