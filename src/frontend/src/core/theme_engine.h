#pragma once

#include "color_math.h"
#include "palette_worker.h"

#include <QObject>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

class ThemeEngine : public QObject {
    Q_OBJECT
    Q_PROPERTY(double alpha READ alpha WRITE setAlpha NOTIFY alphaChanged)
    Q_PROPERTY(QVariantList palette READ palette NOTIFY paletteChanged)

  public:
    explicit ThemeEngine(QObject *parent = nullptr);

    double alpha() const;
    void setAlpha(double alpha);
    QVariantList palette() const;

    Q_INVOKABLE void applyFromImage(const QUrl &url);
    Q_INVOKABLE void reset();

  signals:
    void colorsChanged(QVariantMap tokens);
    void alphaChanged();
    void paletteChanged();

  private:
    void applyPalette(const QList<RgbColor> &palette);
    void publish(const RgbColor &dominant, const QList<RgbColor> &palette);
    void publishReset();

    PaletteWorker m_palettes;
    double m_alpha = 1.0;
    bool m_hasColors = false;
    RgbColor m_dominant;
    QList<RgbColor> m_palette;
};
