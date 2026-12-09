#include "median_cut.h"

#include <QHash>

#include <algorithm>
#include <utility>

// ============================
// Config
// ============================

namespace {

constexpr int kChannelCount = 3;
constexpr int kChannelMaxValue = 255;
constexpr int kBitsPerChannel = 8;

} // namespace

// ============================
// Types
// ============================

namespace {

struct ColorCount {
    RgbColor color;
    qint64 count = 0;
};

struct Box {
    qsizetype begin = 0;
    qsizetype end = 0;
    qint64 population = 0;
};

enum class Channel { Red, Green, Blue };

} // namespace

// ============================
// Helpers
// ============================

namespace {

int channelValue(const RgbColor &color, Channel channel) {
    switch (channel) {
    case Channel::Red:
        return color.red;
    case Channel::Green:
        return color.green;
    case Channel::Blue:
        return color.blue;
    }
    return color.red;
}

QList<ColorCount> histogram(const QImage &image) {
    QHash<quint32, qint64> counts;
    const QImage rgb = image.convertToFormat(QImage::Format_RGB32);
    for (int y = 0; y < rgb.height(); ++y) {
        const QRgb *row = reinterpret_cast<const QRgb *>(rgb.constScanLine(y));
        for (int x = 0; x < rgb.width(); ++x) {
            const quint32 key = (quint32(qRed(row[x])) << (2 * kBitsPerChannel))
                                | (quint32(qGreen(row[x])) << kBitsPerChannel) | quint32(qBlue(row[x]));
            ++counts[key];
        }
    }

    QList<ColorCount> entries;
    entries.reserve(counts.size());
    for (auto it = counts.constBegin(); it != counts.constEnd(); ++it) {
        const quint32 key = it.key();
        const RgbColor color{int((key >> (2 * kBitsPerChannel)) & kChannelMaxValue),
                             int((key >> kBitsPerChannel) & kChannelMaxValue), int(key & kChannelMaxValue)};
        entries.append(ColorCount{color, it.value()});
    }
    return entries;
}

Box makeBox(const QList<ColorCount> &entries, qsizetype begin, qsizetype end) {
    Box box{begin, end, 0};
    for (qsizetype i = begin; i < end; ++i) {
        box.population += entries[i].count;
    }
    return box;
}

// Channel with the widest value range inside the box.
Channel widestChannel(const QList<ColorCount> &entries, const Box &box) {
    int lows[kChannelCount] = {kChannelMaxValue, kChannelMaxValue, kChannelMaxValue};
    int highs[kChannelCount] = {0, 0, 0};
    for (qsizetype i = box.begin; i < box.end; ++i) {
        const RgbColor &color = entries[i].color;
        const int values[kChannelCount] = {color.red, color.green, color.blue};
        for (int c = 0; c < kChannelCount; ++c) {
            lows[c] = std::min(lows[c], values[c]);
            highs[c] = std::max(highs[c], values[c]);
        }
    }
    int widest = 0;
    for (int c = 1; c < kChannelCount; ++c) {
        if (highs[c] - lows[c] > highs[widest] - lows[widest]) {
            widest = c;
        }
    }
    return static_cast<Channel>(widest);
}

// Index of the most populated box that holds at least two distinct colors, or -1 when none can split.
qsizetype splittableBox(const QList<Box> &boxes) {
    qsizetype best = -1;
    for (qsizetype i = 0; i < boxes.size(); ++i) {
        const bool splittable = boxes[i].end - boxes[i].begin >= 2;
        if (splittable && (best < 0 || boxes[i].population > boxes[best].population)) {
            best = i;
        }
    }
    return best;
}

// Sorts the box along its widest channel and cuts it where half of the population lies.
void splitBox(QList<ColorCount> &entries, QList<Box> &boxes, qsizetype index) {
    const Box box = boxes[index];
    const Channel channel = widestChannel(entries, box);
    std::sort(entries.begin() + box.begin, entries.begin() + box.end,
              [channel](const ColorCount &a, const ColorCount &b) {
                  return channelValue(a.color, channel) < channelValue(b.color, channel);
              });

    qint64 running = 0;
    qsizetype cut = box.begin + 1;
    for (qsizetype i = box.begin; i < box.end; ++i) {
        running += entries[i].count;
        if (running * 2 >= box.population) {
            cut = i + 1;
            break;
        }
    }
    cut = std::clamp(cut, box.begin + 1, box.end - 1);

    boxes[index] = makeBox(entries, box.begin, cut);
    boxes.append(makeBox(entries, cut, box.end));
}

RgbColor averageColor(const QList<ColorCount> &entries, const Box &box) {
    if (box.population == 0) {
        return {};
    }
    qint64 red = 0;
    qint64 green = 0;
    qint64 blue = 0;
    for (qsizetype i = box.begin; i < box.end; ++i) {
        const qint64 count = entries[i].count;
        red += entries[i].color.red * count;
        green += entries[i].color.green * count;
        blue += entries[i].color.blue * count;
    }
    return RgbColor{int(red / box.population), int(green / box.population), int(blue / box.population)};
}

} // namespace

// ============================
// Main logic
// ============================

QList<RgbColor> medianCutPalette(const QImage &image, int colorCount) {
    if (image.isNull() || colorCount < 1) {
        return {};
    }
    QList<ColorCount> entries = histogram(image);
    if (entries.isEmpty()) {
        return {};
    }

    QList<Box> boxes{makeBox(entries, 0, entries.size())};
    while (boxes.size() < colorCount) {
        const qsizetype index = splittableBox(boxes);
        if (index < 0) {
            break;
        }
        splitBox(entries, boxes, index);
    }

    std::stable_sort(boxes.begin(), boxes.end(),
                     [](const Box &a, const Box &b) { return a.population > b.population; });

    QList<RgbColor> palette;
    palette.reserve(boxes.size());
    for (const Box &box : std::as_const(boxes)) {
        palette.append(averageColor(entries, box));
    }
    return palette;
}
