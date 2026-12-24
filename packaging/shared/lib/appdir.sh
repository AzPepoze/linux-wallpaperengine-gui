#!/usr/bin/env bash
# Builds a self-contained AppDir (both binaries + bundled Qt) shared by the AppImage and tarball packages.
# Source it, then call build_appdir <appdir>.

# ============================
# Config
# ============================
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly ROOT_DIR
readonly APP_ID="linux-wallpaperengine-gui"
readonly DESKTOP_ID="io.github.AzPepoze.linux-wallpaperengine-gui"
readonly BACKEND_BIN="${ROOT_DIR}/build/backend/${APP_ID}"
readonly UI_BIN="${ROOT_DIR}/build/linux/x86_64/release/${APP_ID}-qt"
# Fetched by the steam target during xmake build; the app loads it from next to itself.
readonly STEAM_LIB="${ROOT_DIR}/build/third_party/steamworks/linux64/libsteam_api.so"
readonly DESKTOP_FILE="${ROOT_DIR}/packaging/shared/assets/${DESKTOP_ID}.desktop"
readonly ICON_FILE="${ROOT_DIR}/packaging/shared/assets/${DESKTOP_ID}.png"
readonly QML_SOURCES="${ROOT_DIR}/src/frontend/qml"
readonly TOOLS_DIR="${ROOT_DIR}/build/tools"
readonly DIST_DIR="${ROOT_DIR}/dist"
readonly LINUXDEPLOY_TAG="1-alpha-20251107-1"
readonly PLUGIN_QT_TAG="1-alpha-20250213-1"
readonly PLUGIN_APPIMAGE_TAG="1-alpha-20250213-1"
readonly RELEASES_URL="https://github.com/linuxdeploy"
# Optional libs of third-party image plugins (KDE kimageformats) that some distros ship without.
readonly EXCLUDED_LIBS=(libjpegxr.so libjxrglue.so)
readonly QMAKE_CANDIDATES=(qmake6 /usr/lib/qt6/bin/qmake /usr/lib64/qt6/bin/qmake)

# ============================
# Helpers
# ============================
fetch_tool() {
    local repo="$1" tag="$2" file="$3"
    local dest="${TOOLS_DIR}/${tag}/${file}"
    if [[ ! -x "${dest}" ]]; then
        mkdir -p "$(dirname "${dest}")"
        curl --fail --silent --show-error --location --max-time 300 \
            --output "${dest}" "${RELEASES_URL}/${repo}/releases/download/${tag}/${file}"
        chmod +x "${dest}"
    fi
    ln -sf "${dest}" "${TOOLS_DIR}/${file}"
}

fetch_tools() {
    fetch_tool linuxdeploy "${LINUXDEPLOY_TAG}" linuxdeploy-x86_64.AppImage
    fetch_tool linuxdeploy-plugin-qt "${PLUGIN_QT_TAG}" linuxdeploy-plugin-qt-x86_64.AppImage
    fetch_tool linuxdeploy-plugin-appimage "${PLUGIN_APPIMAGE_TAG}" linuxdeploy-plugin-appimage-x86_64.AppImage
}

# `qmake` on PATH is Qt 5 on some distros; the Qt plugin must see Qt 6.
find_qmake6() {
    local candidate
    for candidate in "${QMAKE_CANDIDATES[@]}"; do
        if command -v "${candidate}" >/dev/null; then
            command -v "${candidate}"
            return
        fi
    done
    echo "Qt 6 qmake not found (tried: ${QMAKE_CANDIDATES[*]})" >&2
    exit 1
}

require_binaries() {
    local bin
    for bin in "${BACKEND_BIN}" "${UI_BIN}" "${STEAM_LIB}"; do
        if [[ ! -f "${bin}" ]]; then
            echo "missing ${bin}: build the app and backend first (see docs/building.md)" >&2
            exit 1
        fi
    done
}

# ============================
# Main logic
# ============================
# Lists the Wayland platform plugins this Qt has (libqwayland.so on Qt 6.8+, -egl/-generic before).
wayland_platform_plugins() {
    local plugin_dir
    plugin_dir="$("$1" -query QT_INSTALL_PLUGINS)/platforms"
    find "${plugin_dir}" -maxdepth 1 -name 'libqwayland*.so' -printf '%f;'
}

# The Qt plugin only bundles image plugins that are installed; without this one the SVG icons are blank.
require_svg_plugin() {
    local plugin
    plugin="$("$1" -query QT_INSTALL_PLUGINS)/imageformats/libqsvg.so"
    if [[ ! -f "${plugin}" ]]; then
        echo "Qt SVG image plugin not found: install the Qt 6 SVG package" >&2
        exit 1
    fi
}

# Runs linuxdeploy on <appdir>; extra args (e.g. --output appimage) are passed through.
build_appdir() {
    local appdir="$1"
    shift
    local excludes=() lib
    for lib in "${EXCLUDED_LIBS[@]}"; do
        excludes+=(--exclude-library "${lib}")
    done
    require_binaries
    fetch_tools
    rm -rf "${appdir}"
    mkdir -p "${appdir}/usr/bin" "${DIST_DIR}"
    # The tray app looks for the UI next to itself (src/backend/internal/ui/launcher).
    install -m 755 "${BACKEND_BIN}" "${UI_BIN}" "${appdir}/usr/bin/"
    install -m 644 "${ICON_FILE}" "${appdir}/usr/bin/icon.png"
    install -m 755 "${STEAM_LIB}" "${appdir}/usr/bin/"
    local qmake wayland_plugins
    qmake="$(find_qmake6)"
    wayland_plugins="$(wayland_platform_plugins "${qmake}")"
    if [[ -z "${wayland_plugins}" ]]; then
        echo "Qt Wayland platform plugin not found: install the Qt 6 Wayland package" >&2
        exit 1
    fi
    require_svg_plugin "${qmake}"
    # linuxdeploy's bundled strip cannot read newer ELF sections (.relr.dyn) on current distros.
    QMAKE="${qmake}" EXTRA_PLATFORM_PLUGINS="${wayland_plugins}" EXTRA_QT_MODULES="waylandcompositor" PATH="${TOOLS_DIR}:${PATH}" QML_SOURCES_PATHS="${QML_SOURCES}" APPIMAGE_EXTRACT_AND_RUN=1 NO_STRIP=1 \
        "${TOOLS_DIR}/linuxdeploy-x86_64.AppImage" \
        --appdir "${appdir}" \
        --executable "${appdir}/usr/bin/${APP_ID}" \
        --executable "${appdir}/usr/bin/${APP_ID}-qt" \
        --desktop-file "${DESKTOP_FILE}" \
        --icon-file "${ICON_FILE}" \
        --plugin qt \
        "${excludes[@]}" \
        "$@"
}
