#include "desktop_actions.h"
#include "i18n.h"

#include <QGuiApplication>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QTimer>

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    if (argc < 2) {
        return 2;
    }
    const QString outputPath = QString::fromLocal8Bit(argv[1]);
    const int width = argc > 2 ? QString::fromLocal8Bit(argv[2]).toInt() : 1200;
    const int height = argc > 3 ? QString::fromLocal8Bit(argv[3]).toInt() : 800;

    I18n i18n;
    DesktopActions desktop;
    QQmlApplicationEngine engine;
    engine.addImportPath(QStringLiteral(LWPE_GUI_QML_IMPORT_DIR));
    engine.rootContext()->setContextProperty(QStringLiteral("previewWidth"), width);
    engine.rootContext()->setContextProperty(QStringLiteral("previewHeight"), height);
    engine.rootContext()->setContextProperty(QStringLiteral("previewI18n"), &i18n);
    engine.rootContext()->setContextProperty(QStringLiteral("previewDesktop"), &desktop);
    engine.load(QUrl::fromLocalFile(QStringLiteral(LWPE_GUI_SETTINGS_PREVIEW_QML)));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    if (!window) {
        return 1;
    }
    QTimer::singleShot(1500, &app, [window, outputPath, &app] {
        const bool saved = window->grabWindow().save(outputPath);
        app.exit(saved ? 0 : 1);
    });
    return app.exec();
}
