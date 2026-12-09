#include "sidebar_theme.h"

#include "color_math.h"

#include <QColor>
#include <QVariantList>

// ============================
// Config
// ============================

namespace {

constexpr double kBackgroundBrightness = 0.3;
constexpr double kTextOpacity = 0.87;
constexpr double kMutedOpacity = 0.6;
constexpr double kBorderOpacity = 0.15;
constexpr double kBorderHoverOpacity = 0.3;
constexpr double kSurfaceHoverOpacity = 0.2;
constexpr double kDropdownDarken = 0.85;

const RgbColor kBlack{0, 0, 0};
const RgbColor kWhite{255, 255, 255};
const RgbColor kDefaultBackground{30, 30, 30};

// Static values of the Svelte sidebar shell (isolated from the global theme).
const QColor kStaticPrimary(0, 123, 255);
const QColor kStaticPrimaryHover(83, 166, 255);
const QColor kStaticSurface(61, 61, 61, 102);
const QColor kStaticWhite(255, 255, 255);
const QColor kStaticBackground(30, 30, 30);
const QColor kSecondaryBackground(42, 42, 42);
const QColor kDanger(239, 68, 68);

} // namespace

// ============================
// Types
// ============================

namespace {

struct DynamicColors {
    RgbColor background = kDefaultBackground;
    QColor text = QColor(255, 255, 255, 222);
    QColor btnText = QColor(30, 30, 30);
    QColor track = QColor(255, 255, 255, 222);
    QList<RgbColor> palette;
};

} // namespace

// ============================
// Helpers
// ============================

namespace {

QColor opaque(const RgbColor &color) {
    return QColor(color.red, color.green, color.blue);
}

QColor withOpacity(QColor color, double opacity) {
    color.setAlphaF(opacity);
    return color;
}

QColor textOn(bool onLight) {
    return withOpacity(opaque(onLight ? kBlack : kWhite), kTextOpacity);
}

QColor darken(const RgbColor &color, double factor) {
    return QColor(static_cast<int>(color.red * factor), static_cast<int>(color.green * factor),
                  static_cast<int>(color.blue * factor));
}

QString hex(const QColor &color) {
    return color.name(QColor::HexArgb);
}

DynamicColors dynamicColorsFrom(const QList<RgbColor> &palette) {
    if (palette.isEmpty()) {
        return {};
    }
    const RgbColor dominant = palette.first();
    const RgbColor capped = adjustBrightness(dominant, kBackgroundBrightness);
    const bool targetIsLight = !isLight(dominant);

    DynamicColors colors;
    colors.background = capped;
    colors.text = textOn(isLight(capped));
    colors.palette = palette;

    RgbColor accent = targetIsLight ? kWhite : kBlack;
    for (const RgbColor &candidate : palette) {
        if (isLight(candidate) == targetIsLight) {
            accent = candidate;
            break;
        }
    }
    colors.track = opaque(accent);
    colors.btnText = textOn(isLight(accent));
    return colors;
}

QVariantMap dynamicTokens(const DynamicColors &colors) {
    const QColor background = opaque(colors.background);
    QVariantList palette;
    for (const RgbColor &color : colors.palette) {
        palette.append(QVariant(QVariantList{color.red, color.green, color.blue}));
    }
    return QVariantMap{
        {QStringLiteral("dynamic"), true},
        {QStringLiteral("background"), hex(background)},
        {QStringLiteral("bgDropdown"), hex(darken(colors.background, kDropdownDarken))},
        {QStringLiteral("text"), hex(colors.text)},
        {QStringLiteral("textMuted"), hex(withOpacity(colors.text, colors.text.alphaF() * kMutedOpacity))},
        {QStringLiteral("btnPrimaryBg"), hex(colors.track)},
        {QStringLiteral("btnPrimaryHoverBg"), hex(colors.text)},
        {QStringLiteral("btnText"), hex(colors.btnText)},
        {QStringLiteral("borderColor"), hex(withOpacity(colors.text, kBorderOpacity))},
        {QStringLiteral("borderColorHover"), hex(withOpacity(colors.text, kBorderHoverOpacity))},
        {QStringLiteral("bgSurface"), hex(Qt::transparent)},
        {QStringLiteral("bgSurfaceHover"), hex(withOpacity(colors.track, kSurfaceHoverOpacity))},
        {QStringLiteral("bgSurfaceActive"), hex(Qt::transparent)},
        {QStringLiteral("btnSecondaryBg"), hex(kSecondaryBackground)},
        {QStringLiteral("danger"), hex(kDanger)},
        {QStringLiteral("palette"), palette},
    };
}

QVariantMap staticTokens() {
    const QColor text = textOn(false);
    return QVariantMap{
        {QStringLiteral("dynamic"), false},
        {QStringLiteral("background"), hex(kStaticBackground)},
        {QStringLiteral("bgDropdown"), hex(kStaticBackground)},
        {QStringLiteral("text"), hex(text)},
        {QStringLiteral("textMuted"), hex(withOpacity(kStaticWhite, 0.4))},
        {QStringLiteral("btnPrimaryBg"), hex(kStaticPrimary)},
        {QStringLiteral("btnPrimaryHoverBg"), hex(kStaticPrimaryHover)},
        {QStringLiteral("btnText"), hex(text)},
        {QStringLiteral("borderColor"), hex(withOpacity(kStaticWhite, 0.15))},
        {QStringLiteral("borderColorHover"), hex(withOpacity(kStaticWhite, 0.3))},
        {QStringLiteral("bgSurface"), hex(kStaticSurface)},
        {QStringLiteral("bgSurfaceHover"), hex(withOpacity(kStaticWhite, 0.15))},
        {QStringLiteral("bgSurfaceActive"), hex(withOpacity(kStaticWhite, 0.08))},
        {QStringLiteral("btnSecondaryBg"), hex(kSecondaryBackground)},
        {QStringLiteral("danger"), hex(kDanger)},
        {QStringLiteral("palette"), QVariantList{}},
    };
}

} // namespace

// ============================
// Main logic
// ============================

SidebarThemeProvider::SidebarThemeProvider(QObject *parent)
    : QObject(parent), m_tokens(dynamicTokens(dynamicColorsFrom({}))) {
    connect(&m_palettes, &PaletteWorker::ready, this, &SidebarThemeProvider::applyPalette);
}

int SidebarThemeProvider::revision() const {
    return m_revision;
}

QVariantMap SidebarThemeProvider::tokensFor(const QUrl &previewUrl, bool dynamicTheme) {
    if (!dynamicTheme) {
        return staticTokens();
    }
    const QString key = previewUrl.toString();
    if (key == m_pendingKey) {
        return m_tokens;
    }
    m_pendingKey = key;
    if (key == m_tokensKey) {
        m_palettes.cancel();
    } else {
        m_palettes.request(previewUrl);
    }
    return m_tokens;
}

void SidebarThemeProvider::applyPalette(const QList<RgbColor> &palette) {
    m_tokens = dynamicTokens(dynamicColorsFrom(palette));
    m_tokensKey = m_pendingKey;
    ++m_revision;
    emit revisionChanged();
}
