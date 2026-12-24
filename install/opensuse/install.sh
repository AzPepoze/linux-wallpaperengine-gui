# shellcheck shell=bash
# openSUSE: no package is published in the releases, so the portable tarball is used and zypper installs the libraries.

# shellcheck disable=SC2034
PKG_SUFFIX=""
PM_YES_FLAG="--non-interactive"

install_packages() {
    as_root zypper "${YES_FLAGS[@]}" install "$@"
}
