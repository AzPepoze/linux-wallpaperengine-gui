#include "preview_item.h"
#include "preview_player.h"

#include <QQmlEngine>
#include <QtQml/qqml.h>

// ============================
// Config
// ============================

namespace {

constexpr char kModuleUri[] = "LwpeGui.Preview";
constexpr int kModuleMajor = 1;
constexpr int kModuleMinor = 0;
constexpr char kItemName[] = "PreviewItem";
constexpr char kPlayerName[] = "PreviewPlayer";

} // namespace

// ============================
// Helpers
// ============================

namespace {

QObject *playerSingleton(QQmlEngine *, QJSEngine *) {
    QObject *player = PreviewPlayer::instance();
    QQmlEngine::setObjectOwnership(player, QQmlEngine::CppOwnership);
    return player;
}

// Static registration so every binary that links this module can import LwpeGui.Preview.
void registerPreviewTypes() {
    qmlRegisterType<PreviewItem>(kModuleUri, kModuleMajor, kModuleMinor, kItemName);
    qmlRegisterSingletonType<PreviewPlayer>(kModuleUri, kModuleMajor, kModuleMinor, kPlayerName, playerSingleton);
}

} // namespace

// ============================
// Entry point
// ============================

Q_CONSTRUCTOR_FUNCTION(registerPreviewTypes)
