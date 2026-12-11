#pragma once

#include "palette_worker.h"

#include <QObject>
#include <QString>
#include <QUrl>
#include <QVariantMap>

// Colors for the home sidebar, computed from the wallpaper preview when the dynamic theme is on.
class SidebarThemeProvider : public QObject {
    Q_OBJECT
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)

  public:
    explicit SidebarThemeProvider(QObject *parent = nullptr);

    int revision() const;

    // Color keys are #AARRGGBB strings; "palette" is a list of [r, g, b] integer triples. Values match what the Svelte
    // sidebar shell resolves. A new preview returns the last applied colors at once; revision changes when they are
    // ready.
    Q_INVOKABLE QVariantMap tokensFor(const QUrl &previewUrl, bool dynamicTheme);

  signals:
    void revisionChanged();

  private:
    void applyPalette(const QList<RgbColor> &palette);

    PaletteWorker m_palettes;
    QString m_pendingKey;
    QString m_tokensKey;
    QVariantMap m_tokens;
    int m_revision = 0;
};
