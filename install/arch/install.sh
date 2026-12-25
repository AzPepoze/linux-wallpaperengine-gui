# shellcheck shell=bash
# Arch-based distros: the release .pkg.tar.zst through pacman, or an AUR package through yay or paru.

# shellcheck disable=SC2034
PKG_SUFFIX=".pkg.tar.zst"
PM_YES_FLAG="--noconfirm"

install_packages() {
    as_root pacman -S --needed "${YES_FLAGS[@]}" "$@"
}

install_native_file() {
    as_root pacman -U "${YES_FLAGS[@]}" "$1"
}

AUR_HELPERS=(yay paru)

find_aur_helper() {
    local helper
    for helper in "${AUR_HELPERS[@]}"; do
        if command -v "$helper" >/dev/null 2>&1; then
            echo "$helper"
            return 0
        fi
    done
    return 1
}

# Prints the chosen number: 1 release package, 2 AUR -bin, 3 AUR -git.
ask_source() {
    local answer
    while true; do
        printf 'Arch detected. Install from:\n' >&2
        printf '  1) Release package (GitHub)\n' >&2
        printf '  2) AUR: %s-bin (latest release)\n' "$APP_NAME" >&2
        printf '  3) AUR: %s-git (newest code)\n' "$APP_NAME" >&2
        printf 'Choice [2]: ' >&2
        read -r answer < /dev/tty || return 1
        case "$answer" in
            "") echo 2; return 0 ;;
            1 | 2 | 3) echo "$answer"; return 0 ;;
            *) log_warn "Type 1, 2 or 3" ;;
        esac
    done
}

install_from_aur() {
    local helper="$1" package="$2"
    set_yes_flags
    run_on_tty "$helper" -S "${YES_FLAGS[@]}" "$package"
}

# AUR helpers refuse to run as root, and unattended runs keep the release package.
install_for_distro() {
    local helper choice
    if (( EUID == 0 )) || assume_yes || ! has_tty || ! helper="$(find_aur_helper)"; then
        install_release
        return
    fi
    choice="$(ask_source)" || return 1
    case "$choice" in
        1) install_release ;;
        2) install_from_aur "$helper" "${APP_NAME}-bin" ;;
        3) install_from_aur "$helper" "${APP_NAME}-git" ;;
    esac
}
