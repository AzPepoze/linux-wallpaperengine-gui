#include "i18n.h"
#include "log_model.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QTimer>
#include <QUrl>

// ============================
// Config
// ============================

namespace {

constexpr char kOutputArgument[] = "--out";
constexpr int kRenderDelayMs = 600;
constexpr char kLanguage[] = "en";

} // namespace

// ============================
// Helpers
// ============================

namespace {

void seedSampleLogs(LogModel &store) {
    store.appendText(LogSource::Backend, QStringLiteral("[Backend] Starting wallpaper engine"));
    store.appendText(LogSource::Backend, QStringLiteral("[Backend] Connected to renderer"));
    store.appendText(LogSource::Frontend, QStringLiteral("Theme applied"));
    store.appendText(LogSource::Wallpaper, QStringLiteral("[Wallpaper] Loaded scene 12345 OK"));
    store.appendText(LogSource::Backend, QStringLiteral("[Backend] WARNING: texture cache is 90% full"));
    store.appendText(LogSource::Frontend, QStringLiteral("ERROR: thumbnail request failed"));
    store.appendText(LogSource::Wallpaper, QStringLiteral("[Wallpaper] Success: frame 240 rendered"));
    store.appendText(LogSource::Backend, QStringLiteral("[Frontend] Failed to open preview"));
}

QString outputPath(const QStringList &arguments) {
    const int index = arguments.indexOf(QLatin1String(kOutputArgument));
    return index >= 0 && index + 1 < arguments.size() ? arguments.at(index + 1) : QStringLiteral("logs.png");
}

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    const QString output = outputPath(app.arguments());

    LogModel store;
    seedSampleLogs(store);
    LogFilterModel filter(&store);
    I18n i18n;
    i18n.setLanguage(QLatin1String(kLanguage));

    QQmlApplicationEngine engine;
    engine.addImportPath(QStringLiteral(LWPE_GUI_QML_IMPORT_DIR));
    engine.rootContext()->setContextProperty(QStringLiteral("testLogs"), &filter);
    engine.rootContext()->setContextProperty(QStringLiteral("I18n"), &i18n);
    engine.load(QUrl::fromLocalFile(QStringLiteral(LWPE_GUI_LOGS_SHOT_QML)));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    if (!window) {
        return 1;
    }
    QTimer::singleShot(kRenderDelayMs, &app, [window, output, &app] {
        window->grabWindow().save(output);
        app.quit();
    });
    return app.exec();
}
