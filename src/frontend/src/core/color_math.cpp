#include "color_math.h"

#include <QtGlobal>

#include <algorithm>
#include <cmath>

// ============================
// Config
// ============================

namespace {

constexpr double kChannelMax = 255.0;
constexpr double kLightThreshold = 127.5;
constexpr double kRedWeight = 0.299;
constexpr double kGreenWeight = 0.587;
constexpr double kBlueWeight = 0.114;
constexpr int kHueSectors = 6;

} // namespace

// ============================
// Types
// ============================

namespace {

struct Hsv {
    double hue = 0.0;
    double saturation = 0.0;
    double value = 0.0;
};

} // namespace

// ============================
// Helpers
// ============================

namespace {

Hsv toHsv(const RgbColor &color) {
    const double r = color.red / kChannelMax;
    const double g = color.green / kChannelMax;
    const double b = color.blue / kChannelMax;
    const double maxValue = std::max({r, g, b});
    const double minValue = std::min({r, g, b});
    const double delta = maxValue - minValue;

    Hsv hsv;
    hsv.value = maxValue;
    hsv.saturation = maxValue == 0.0 ? 0.0 : delta / maxValue;
    if (delta == 0.0) {
        return hsv;
    }
    if (maxValue == r) {
        hsv.hue = (g - b) / delta + (g < b ? kHueSectors : 0);
    } else if (maxValue == g) {
        hsv.hue = (b - r) / delta + 2;
    } else {
        hsv.hue = (r - g) / delta + 4;
    }
    hsv.hue /= kHueSectors;
    return hsv;
}

RgbColor fromHsv(const Hsv &hsv) {
    const double scaled = hsv.hue * kHueSectors;
    const int sector = static_cast<int>(std::floor(scaled)) % kHueSectors;
    const double fraction = scaled - std::floor(scaled);
    const double v = hsv.value;
    const double p = v * (1 - hsv.saturation);
    const double q = v * (1 - fraction * hsv.saturation);
    const double t = v * (1 - (1 - fraction) * hsv.saturation);

    double r = 0.0;
    double g = 0.0;
    double b = 0.0;
    switch (sector) {
    case 0:
        r = v;
        g = t;
        b = p;
        break;
    case 1:
        r = q;
        g = v;
        b = p;
        break;
    case 2:
        r = p;
        g = v;
        b = t;
        break;
    case 3:
        r = p;
        g = q;
        b = v;
        break;
    case 4:
        r = t;
        g = p;
        b = v;
        break;
    default:
        r = v;
        g = p;
        b = q;
        break;
    }
    return RgbColor{qRound(r * kChannelMax), qRound(g * kChannelMax), qRound(b * kChannelMax)};
}

} // namespace

// ============================
// Main logic
// ============================

bool isLight(const RgbColor &color) {
    const double perceived = std::sqrt(kRedWeight * color.red * color.red + kGreenWeight * color.green * color.green
                                       + kBlueWeight * color.blue * color.blue);
    return perceived > kLightThreshold;
}

RgbColor adjustBrightness(const RgbColor &color, double maxValue) {
    Hsv hsv = toHsv(color);
    hsv.value = std::min(hsv.value, maxValue);
    return fromHsv(hsv);
}

QString toCssList(const RgbColor &color) {
    return QStringLiteral("%1,%2,%3").arg(color.red).arg(color.green).arg(color.blue);
}
