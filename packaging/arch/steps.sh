#!/usr/bin/env bash
# Shared build and package steps for every Arch PKGBUILD.
# Usage: steps.sh build <srcroot> | steps.sh package <srcroot> <pkgdir>
set -euo pipefail

# ============================
# Config
# ============================
APP_NAME=linux-wallpaperengine-gui
LIB_DIR="/usr/lib/${APP_NAME}"

# ============================
# Build
# ============================
build_app() {
    local root
    root="$(cd "$1" && pwd)"
    cd "${root}"
    xmake f -y -m release
    xmake build
    mkdir -p build/backend
    cd src/backend
    # Arch Go package guidelines: hardened, reproducible build
    export CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}" CGO_LDFLAGS="${LDFLAGS:-}"
    export GOFLAGS="-buildmode=pie -trimpath -ldflags=-linkmode=external -mod=readonly -modcacherw"
    go build -o "${root}/build/backend/${APP_NAME}" main.go
}

# ============================
# Package
# ============================
install_binaries() {
    local pkgdir="$1"
    install -Dm755 "build/backend/${APP_NAME}" "${pkgdir}${LIB_DIR}/${APP_NAME}"
    install -Dm755 "build/linux/x86_64/release/${APP_NAME}-qt" "${pkgdir}${LIB_DIR}/${APP_NAME}-qt"
    install -Dm755 "build/third_party/steamworks/linux64/libsteam_api.so" "${pkgdir}${LIB_DIR}/libsteam_api.so"
    install -Dm755 "packaging/shared/lib/launch.sh" "${pkgdir}${LIB_DIR}/launch.sh"
    install -Dm644 "src/backend/internal/platform/requirements/deps.tsv" "${pkgdir}${LIB_DIR}/deps.tsv"
    install -dm755 "${pkgdir}/usr/bin"
    ln -s "${LIB_DIR}/launch.sh" "${pkgdir}/usr/bin/${APP_NAME}"
}

install_desktop_files() {
    local pkgdir="$1"
    install -Dm644 "packaging/shared/assets/io.github.AzPepoze.linux-wallpaperengine-gui.desktop" "${pkgdir}/usr/share/applications/io.github.AzPepoze.linux-wallpaperengine-gui.desktop"
    install -Dm644 "packaging/shared/assets/io.github.AzPepoze.linux-wallpaperengine-gui.png" "${pkgdir}/usr/share/icons/hicolor/512x512/apps/io.github.AzPepoze.linux-wallpaperengine-gui.png"
    install -Dm644 "packaging/shared/assets/io.github.AzPepoze.${APP_NAME}.metainfo.xml" "${pkgdir}/usr/share/metainfo/io.github.AzPepoze.${APP_NAME}.metainfo.xml"
}

install_license() {
    local pkgdir="$1"
    install -Dm644 LICENSE "${pkgdir}/usr/share/licenses/${APP_NAME}/LICENSE"
}

package_app() {
    local root pkgdir
    root="$(cd "$1" && pwd)"
    pkgdir="$2"
    cd "${root}"
    install_binaries "${pkgdir}"
    install_desktop_files "${pkgdir}"
    install_license "${pkgdir}"
}

# ============================
# Entry point
# ============================
main() {
    local command="${1:-}"
    case "${command}" in
        build) build_app "${2:?usage: steps.sh build <srcroot>}" ;;
        package) package_app "${2:?usage: steps.sh package <srcroot> <pkgdir>}" "${3:?usage: steps.sh package <srcroot> <pkgdir>}" ;;
        *)
            echo "usage: steps.sh build <srcroot> | steps.sh package <srcroot> <pkgdir>" >&2
            exit 2
            ;;
    esac
}

main "$@"
