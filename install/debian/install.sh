# shellcheck shell=bash
# Debian and Ubuntu: native .deb packages through apt-get.

# shellcheck disable=SC2034
PKG_SUFFIX=".deb"
PM_YES_FLAG="-y"

install_packages() {
    as_root apt-get update
    as_root apt-get install "${YES_FLAGS[@]}" "$@"
}

install_native_file() {
    as_root apt-get update
    as_root apt-get install "${YES_FLAGS[@]}" "$1"
}
