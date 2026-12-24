#!/usr/bin/env bash
# Installs what a CI job needs to build.
# Usage: packaging/shared/ci/install-build-deps.sh <backend|qt|deb|portable|rpm>
set -euo pipefail

# ============================
# Config
# ============================
# The tray library (getlantern/systray) uses cgo with GTK and appindicator.
readonly TRAY_PACKAGES=(libgtk-3-dev libayatana-appindicator3-dev pkg-config)
readonly QT_PACKAGES=("${TRAY_PACKAGES[@]}" qt6-base-dev qt6-declarative-dev clang lld)
readonly DEB_PACKAGES=("${QT_PACKAGES[@]}" qt6-wayland)
readonly PORTABLE_PACKAGES=("${DEB_PACKAGES[@]}" qt6-svg-plugins)
readonly FEDORA_PACKAGES=(
    git gcc-c++ clang lld curl tar unzip
    qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtwayland
    gtk3-devel libayatana-appindicator-gtk3-devel pkgconf-pkg-config
)

# ============================
# Helpers
# ============================
die() {
    printf '%s\n' "$1" >&2
    exit 1
}

install_ubuntu() {
    export DEBIAN_FRONTEND=noninteractive
    sudo apt-get update
    sudo -E apt-get install -y --no-install-recommends "$@"
}

# ============================
# Entry point
# ============================
main() {
    case "${1:-}" in
        backend) install_ubuntu "${TRAY_PACKAGES[@]}" ;;
        qt) install_ubuntu "${QT_PACKAGES[@]}" ;;
        deb) install_ubuntu "${DEB_PACKAGES[@]}" ;;
        portable) install_ubuntu "${PORTABLE_PACKAGES[@]}" ;;
        rpm) dnf install -y --setopt=install_weak_deps=False "${FEDORA_PACKAGES[@]}" ;;
        *) die "usage: packaging/shared/ci/install-build-deps.sh <backend|qt|deb|portable|rpm>" ;;
    esac
}

main "$@"
