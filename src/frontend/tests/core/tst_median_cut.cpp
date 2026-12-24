#include "median_cut.h"

#include <QImage>
#include <QTest>
#include "../test_main.h"

// ============================
// Config
// ============================

namespace {

constexpr int kPaletteSize = 8;
constexpr int kSideLength = 64;
constexpr int kLeftWidth = 30;
constexpr int kRightWidth = 10;
constexpr int kHeight = 10;

const QColor kRed(255, 0, 0);
const QColor kBlue(0, 0, 255);

} // namespace

// ============================
// Helpers
// ============================

namespace {

RgbColor toRgb(const QColor &color) {
    return RgbColor{color.red(), color.green(), color.blue()};
}

QImage solidImage(const QColor &color, int width, int height) {
    QImage image(width, height, QImage::Format_RGB32);
    image.fill(color);
    return image;
}

} // namespace

// ============================
// Tests
// ============================

class TstMedianCut : public QObject {
    Q_OBJECT

  private slots:
    void solidImageGivesOneColor();
    void mostPopulatedColorComesFirst();
    void paletteIsCappedAtRequestedSize();
    void emptyInputGivesNoColors();
};

void TstMedianCut::solidImageGivesOneColor() {
    const QList<RgbColor> palette = medianCutPalette(solidImage(QColor(200, 30, 40), 16, 16), kPaletteSize);
    QCOMPARE(palette.size(), 1);
    QCOMPARE(palette.first().red, 200);
    QCOMPARE(palette.first().green, 30);
    QCOMPARE(palette.first().blue, 40);
}

void TstMedianCut::mostPopulatedColorComesFirst() {
    QImage image(kLeftWidth + kRightWidth, kHeight, QImage::Format_RGB32);
    for (int y = 0; y < kHeight; ++y) {
        for (int x = 0; x < kLeftWidth + kRightWidth; ++x) {
            image.setPixelColor(x, y, x < kLeftWidth ? kRed : kBlue);
        }
    }
    const QList<RgbColor> palette = medianCutPalette(image, kPaletteSize);
    QCOMPARE(palette.size(), 2);
    QCOMPARE(palette.at(0), toRgb(kRed));
    QCOMPARE(palette.at(1), toRgb(kBlue));
}

void TstMedianCut::paletteIsCappedAtRequestedSize() {
    QImage image(kSideLength, kSideLength, QImage::Format_RGB32);
    for (int y = 0; y < kSideLength; ++y) {
        for (int x = 0; x < kSideLength; ++x) {
            image.setPixelColor(x, y, QColor(x * 4, y * 4, (x + y) * 2));
        }
    }
    QCOMPARE(medianCutPalette(image, kPaletteSize).size(), kPaletteSize);
}

void TstMedianCut::emptyInputGivesNoColors() {
    QVERIFY(medianCutPalette(QImage(), kPaletteSize).isEmpty());
    QVERIFY(medianCutPalette(solidImage(kRed, 4, 4), 0).isEmpty());
}

LWPE_GUI_REGISTER_TEST(TstMedianCut)
#include "tst_median_cut.moc"
