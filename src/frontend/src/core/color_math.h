#pragma once

#include <QString>

struct RgbColor {
    int red = 0;
    int green = 0;
    int blue = 0;

    bool operator==(const RgbColor &other) const = default;
};

bool isLight(const RgbColor &color);
RgbColor adjustBrightness(const RgbColor &color, double maxValue);
QString toCssList(const RgbColor &color);
