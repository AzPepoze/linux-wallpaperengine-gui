#pragma once

#include <QObject>
#include <QUrl>
#include <QVariantMap>

// Colors for the home sidebar, computed from the wallpaper preview when the dynamic theme is on.
class SidebarThemeProvider : public QObject {
    Q_OBJECT

  public:
    explicit SidebarThemeProvider(QObject *parent = nullptr);

    // Color keys are #AARRGGBB strings; "palette" is a list of [r, g, b] integer triples. Values match what the Svelte
    // sidebar shell resolves.
    Q_INVOKABLE QVariantMap tokensFor(const QUrl &previewUrl, bool dynamicTheme) const;
};
