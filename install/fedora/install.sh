# shellcheck shell=bash
# Fedora: native .rpm packages through dnf.

# shellcheck disable=SC2034
PKG_SUFFIX=".rpm"
PM_YES_FLAG="-y"

install_packages() {
    as_root dnf install "${YES_FLAGS[@]}" "$@"
}

install_native_file() {
    as_root dnf install "${YES_FLAGS[@]}" "$1"
}
