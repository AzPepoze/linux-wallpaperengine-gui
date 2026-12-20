# shellcheck shell=bash
# Arch-based distros: native .pkg.tar.zst packages through pacman.

# shellcheck disable=SC2034
PKG_SUFFIX=".pkg.tar.zst"
PM_YES_FLAG="--noconfirm"

install_packages() {
    as_root pacman -S --needed "${YES_FLAGS[@]}" "$@"
}

install_native_file() {
    as_root pacman -U "${YES_FLAGS[@]}" "$1"
}
