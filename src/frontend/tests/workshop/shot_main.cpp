#include "FakeSteamService.h"
#include "i18n.h"
#include "workshop_model.h"

#include <QGuiApplication>
#include <QImage>
#include <QQmlContext>
#include <QQmlError>
#include <QQuickView>
#include <QTimer>
#include <QUrl>

// ============================
// Config
// ============================

namespace {

constexpr int kSettleMs = 1500;

} // namespace

// ============================
// Entry point
// ============================

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    if (argc < 4) {
        return 2;
    }
    const QString outputPath = QString::fromLocal8Bit(argv[1]);
    const int width = QString::fromLocal8Bit(argv[2]).toInt();
    const int height = QString::fromLocal8Bit(argv[3]).toInt();
    const QString viewMode = argc > 4 ? QString::fromLocal8Bit(argv[4]) : QStringLiteral("grid");

    lwpe_gui::steam::FakeSteamService steam;
    WorkshopModel model;
    I18n i18n;
    i18n.setLanguage(QStringLiteral("en"));

    QQuickView view;
    view.rootContext()->setContextProperty(QStringLiteral("shotViewMode"), viewMode);
    view.rootContext()->setContextProperty(QStringLiteral("steamService"), &steam);
    view.rootContext()->setContextProperty(QStringLiteral("workshopModel"), &model);
    view.rootContext()->setContextProperty(QStringLiteral("i18nService"), &i18n);
    view.setSource(QUrl::fromLocalFile(QStringLiteral(LWPE_GUI_SHOT_QML_FILE)));
    if (view.status() != QQuickView::Ready) {
        for (const QQmlError &error : view.errors())
            qWarning().noquote() << error.toString();
        return 1;
    }
    view.resize(width, height);
    view.show();

    int exitCode = 1;
    QTimer::singleShot(kSettleMs, &app, [&] {
        const QImage image = view.grabWindow();
        exitCode = image.isNull() || !image.save(outputPath) ? 1 : 0;
        app.quit();
    });
    app.exec();
    return exitCode;
}
