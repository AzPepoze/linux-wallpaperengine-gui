#pragma once

#include "color_math.h"

#include <QImage>
#include <QList>

QList<RgbColor> medianCutPalette(const QImage &image, int colorCount);
