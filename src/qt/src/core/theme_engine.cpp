#include "theme_engine.h"

#include "log_categories.h"
#include "median_cut.h"

#include <QImageReader>

// ============================
// Config
// ============================

namespace {

constexpr int kSampleSide = 64;
constexpr int kPaletteSize = 8;
constexpr double kBackgroundBrightness = 0.4;
constexpr double kOverlayAlpha = 0.8;
constexpr RgbColor kResetBackground{29, 29, 29};

constexpr double kTextOpacity = 0.87;
constexpr double kMutedOpacity = 0.6;
constexpr int kModalMixPercent = 10;
constexpr int kPrimaryMixPercent = 30;
constexpr int kPrimaryHoverMixPercent = 40;
constexpr int kSurfaceMixPercent = 40;
constexpr int kSurfaceHoverMixPercent = 30;
constexpr int kSurfaceActiveMixPercent = 20;
constexpr int kSecondaryMixPercent = 15;
constexpr int kSecondaryHoverMixPercent = 25;
constexpr int kBorderMixPercent = 15;
constexpr int kBorderHoverMixPercent = 25;

} // namespace

// ============================
// Helpers
// ============================

namespace {

QString cssRgb(const RgbColor &color) {
    return QStringLiteral("rgb(%1)").arg(toCssList(color));
}

QString cssRgba(const RgbColor &color, double alpha) {
    return QStringLiteral("rgba(%1, %2)").arg(toCssList(color), QString::number(alpha));
}

QString textOpacity(bool onLight, double opacity) {
    const QString channel = onLight ? QStringLiteral("0,0,0") : QStringLiteral("255,255,255");
    return QStringLiteral("rgba(%1,%2)").arg(channel, QString::number(opacity));
}

QString mixed(const QString &base, const QString &mixColor, int percent) {
    return QStringLiteral("color-mix(in srgb, %1, %2 %3%)").arg(base, mixColor).arg(percent);
}

QString mixWith(const RgbColor &color, bool light, int percent) {
    const QString mixColor = light ? QStringLiteral("black") : QStringLiteral("white");
    return mixed(cssRgb(color), mixColor, percent);
}

QString resetBackground(double alpha) {
    return QStringLiteral("rgba(%1, %2, %3, %4)")
        .arg(kResetBackground.red)
        .arg(kResetBackground.green)
        .arg(kResetBackground.blue)
        .arg(QString::number(alpha));
}

QVariantMap buildTokens(const RgbColor &dominant, double alpha) {
    const RgbColor capped = adjustBrightness(dominant, kBackgroundBrightness);
    const bool cappedLight = isLight(capped);
    const bool dominantLight = isLight(dominant);
    const QString cappedCss = cssRgb(capped);

    QVariantMap tokens;
    tokens[QStringLiteral("--bg-app")] = cssRgba(capped, alpha);
    tokens[QStringLiteral("--text-color")] = textOpacity(cappedLight, kTextOpacity);
    tokens[QStringLiteral("--text-inverse")] = textOpacity(!cappedLight, kTextOpacity);
    tokens[QStringLiteral("--text-muted")] = textOpacity(cappedLight, kMutedOpacity);
    tokens[QStringLiteral("--bg-modal")] = mixWith(capped, cappedLight, kModalMixPercent);
    tokens[QStringLiteral("--bg-overlay")] = cssRgba(capped, kOverlayAlpha);
    tokens[QStringLiteral("--bg-surface")] = mixed(cappedCss, QStringLiteral("black"), kSurfaceMixPercent);
    tokens[QStringLiteral("--bg-surface-hover")] =
        mixed(cappedCss, QStringLiteral("black"), kSurfaceHoverMixPercent);
    tokens[QStringLiteral("--bg-surface-active")] =
        mixed(cappedCss, QStringLiteral("black"), kSurfaceActiveMixPercent);
    tokens[QStringLiteral("--btn-primary-bg")] = mixWith(dominant, dominantLight, kPrimaryMixPercent);
    tokens[QStringLiteral("--btn-primary-hover-bg")] =
        mixWith(dominant, dominantLight, kPrimaryHoverMixPercent);
    tokens[QStringLiteral("--primary-raw-rgb")] = toCssList(dominant);
    tokens[QStringLiteral("--btn-secondary-bg")] = mixWith(capped, cappedLight, kSecondaryMixPercent);
    tokens[QStringLiteral("--btn-secondary-hover-bg")] =
        mixWith(capped, cappedLight, kSecondaryHoverMixPercent);
    tokens[QStringLiteral("--border-color")] = mixWith(capped, cappedLight, kBorderMixPercent);
    tokens[QStringLiteral("--border-color-hover")] = mixWith(capped, cappedLight, kBorderHoverMixPercent);
    return tokens;
}

QVariantList paletteAsHex(const QList<RgbColor> &palette) {
    QVariantList hexColors;
    for (const RgbColor &color : palette) {
        hexColors.append(QStringLiteral("#%1%2%3")
                             .arg(color.red, 2, 16, QLatin1Char('0'))
                             .arg(color.green, 2, 16, QLatin1Char('0'))
                             .arg(color.blue, 2, 16, QLatin1Char('0')));
    }
    return hexColors;
}

QSize samplingSize(const QSize &original) {
    if (original.width() <= kSampleSide && original.height() <= kSampleSide) {
        return original;
    }
    return original.scaled(kSampleSide, kSampleSide, Qt::KeepAspectRatio);
}

} // namespace

// ============================
// Main logic
// ============================

ThemeEngine::ThemeEngine(QObject *parent) : QObject(parent) {}

double ThemeEngine::alpha() const {
    return m_alpha;
}

void ThemeEngine::setAlpha(double alpha) {
    if (m_alpha == alpha) {
        return;
    }
    m_alpha = alpha;
    emit alphaChanged();
    if (m_hasColors) {
        publish(m_dominant, m_palette);
    }
}

QVariantList ThemeEngine::palette() const {
    return paletteAsHex(m_palette);
}

void ThemeEngine::applyFromImage(const QUrl &url) {
    if (!url.isLocalFile()) {
        qCWarning(lcTheme) << "Theme source is not a local file:" << url;
        return;
    }
    QImageReader reader(url.toLocalFile());
    const QSize size = reader.size();
    if (!size.isValid()) {
        qCWarning(lcTheme) << "Cannot read theme image:" << url.toLocalFile() << reader.errorString();
        return;
    }
    reader.setScaledSize(samplingSize(size));
    const QImage image = reader.read();
    if (image.isNull()) {
        qCWarning(lcTheme) << "Cannot decode theme image:" << url.toLocalFile() << reader.errorString();
        return;
    }

    const QList<RgbColor> palette = medianCutPalette(image, kPaletteSize);
    if (palette.isEmpty()) {
        qCWarning(lcTheme) << "No colors found in theme image:" << url.toLocalFile();
        return;
    }
    publish(palette.first(), palette);
}

void ThemeEngine::reset() {
    m_hasColors = false;
    m_palette.clear();
    emit paletteChanged();
    publishReset();
}

void ThemeEngine::publish(const RgbColor &dominant, const QList<RgbColor> &palette) {
    const bool paletteChangedNow = m_palette != palette;
    m_dominant = dominant;
    m_palette = palette;
    m_hasColors = true;
    if (paletteChangedNow) {
        emit paletteChanged();
    }
    emit colorsChanged(buildTokens(dominant, m_alpha));
}

void ThemeEngine::publishReset() {
    QVariantMap tokens;
    tokens[QStringLiteral("--bg-app")] = resetBackground(m_alpha);
    emit colorsChanged(tokens);
}
