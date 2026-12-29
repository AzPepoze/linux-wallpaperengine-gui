# shellcheck shell=bash
# Shared functions for install/install.sh and the distro scripts. Sourced, never run directly.

# ============================
# Config
# ============================

RELEASE_API="${LWPE_GUI_INSTALL_RELEASE_API:-https://api.github.com/repos/AzPepoze/linux-wallpaperengine-gui/releases/latest}"
RELEASES_PAGE="https://github.com/AzPepoze/linux-wallpaperengine-gui/releases"
TARBALL_SUFFIX="x86_64.tar.gz"
APP_NAME="linux-wallpaperengine-gui"
APP_ID="io.github.AzPepoze.linux-wallpaperengine-gui"
INSTALL_ROOT="${HOME}/.local/opt"
INSTALL_DIR="${INSTALL_ROOT}/${APP_NAME}"
BIN_DIR="${HOME}/.local/bin"
LAUNCHER="${BIN_DIR}/${APP_NAME}"
DESKTOP_DIR="${HOME}/.local/share/applications"
ICON_DIR="${HOME}/.local/share/icons/hicolor/512x512/apps"
LOG_PREFIX="lwpe-gui-install:"
WARN_COLOR="33"
ERROR_COLOR="31"
BACKEND_NAME="linux-wallpaperengine"
BACKEND_REPO="https://github.com/Almamu/linux-wallpaperengine"
BACKEND_FORK_REPO="https://github.com/AzPepoze/linux-wallpaperengine"

# ============================
# State
# ============================

RELEASE_JSON=""
# YES_FLAGS holds the package manager's no-prompt flag (PM_YES_FLAG from the distro script) when LWPE_GUI_INSTALL_YES=1.
# shellcheck disable=SC2034 # read by the distro scripts
YES_FLAGS=()

# ============================
# Helpers
# ============================

use_color() {
    [[ -t 2 && -z "${NO_COLOR:-}" ]]
}

# Prints one log line to stderr; the color code is empty for plain lines.
print_log() {
    local color="$1" text="$2"
    if [[ -n "$color" ]] && use_color; then
        printf '\033[%sm%s %s\033[0m\n' "$color" "$LOG_PREFIX" "$text" >&2
    else
        printf '%s %s\n' "$LOG_PREFIX" "$text" >&2
    fi
}

log_info() {
    print_log "" "$*"
}

log_warn() {
    print_log "$WARN_COLOR" "warning: $*"
}

log_error() {
    print_log "$ERROR_COLOR" "error: $*"
}

assume_yes() {
    [[ "${LWPE_GUI_INSTALL_YES:-}" == 1 ]]
}

has_tty() {
    (: < /dev/tty) 2>/dev/null
}

# Asks a yes/no question on the terminal. Empty, y or yes is yes.
ask_yes_no() {
    local question="$1" answer
    if assume_yes; then
        return 0
    fi
    if ! has_tty; then
        log_warn "No terminal to ask on, answering no"
        return 1
    fi
    printf '%s [Y/n] ' "$question" >&2
    if ! read -r answer < /dev/tty; then
        return 1
    fi
    case "$answer" in
        "" | y | Y | yes) return 0 ;;
        *) return 1 ;;
    esac
}

# Under `curl | bash` stdin is the script, so the package manager's own prompts read the terminal instead.
run_on_tty() {
    if has_tty; then
        "$@" < /dev/tty
    else
        "$@"
    fi
}

# Runs the command as root directly, or through sudo.
as_root() {
    if (( EUID == 0 )); then
        run_on_tty "$@"
    elif command -v sudo >/dev/null 2>&1; then
        run_on_tty sudo "$@"
    else
        log_error "Root is needed to run: $*. Run this as root or install sudo."
        return 1
    fi
}

# Downloads the latest release's JSON once.
load_release_list() {
    if [[ -n "$RELEASE_JSON" ]]; then
        return 0
    fi
    RELEASE_JSON="$(curl -fsSL "$RELEASE_API")" || {
        log_error "Cannot read the release list: ${RELEASE_API}"
        return 1
    }
}

release_asset_urls() {
    sed -n 's/.*"browser_download_url": *"\([^"]*\)".*/\1/p' <<< "$RELEASE_JSON"
}

set_yes_flags() {
    YES_FLAGS=()
    if assume_yes && [[ -n "${PM_YES_FLAG:-}" ]]; then
        # shellcheck disable=SC2034 # read by the distro scripts
        YES_FLAGS=("$PM_YES_FLAG")
    fi
}

# Prints the first latest-release asset URL that ends with the suffix; returns 1 when none does.
release_asset_url() {
    local suffix="$1" url
    while IFS= read -r url; do
        if [[ "$url" == *"$suffix" ]]; then
            echo "$url"
            return 0
        fi
    done < <(release_asset_urls)
    return 1
}

# Prints the sha256 GitHub lists for the release asset at URL $1. Prints nothing when it lists none.
release_asset_sha256() {
    local url="$1" field digest=""
    while IFS= read -r field; do
        case "$field" in
            '"digest"'*) digest="$(sed -n 's/.*"sha256:\([0-9a-f]\{64\}\)"$/\1/p' <<< "$field")" ;;
            *"\"$url\"")
                printf '%s\n' "$digest"
                return 0
                ;;
            # Another asset's URL: its digest must not carry over to the next one.
            *) digest="" ;;
        esac
    done < <(grep -oE '"(digest|browser_download_url)": *("[^"]*"|null)' <<< "$RELEASE_JSON")
}

# Downloads a release asset and checks it against GitHub's sha256; a file with none fails.
download() {
    local url="$1" dest="$2" sha256
    sha256="$(release_asset_sha256 "$url")"
    if [[ -z "$sha256" ]]; then
        log_error "GitHub lists no checksum for ${url##*/}. Nothing was installed."
        return 1
    fi
    curl -fL --progress-bar -o "$dest" "$url" || return 1
    if ! sha256sum -c --status <<< "${sha256}  ${dest}"; then
        log_error "Checksum check failed for ${url##*/}. Nothing was installed."
        return 1
    fi
}

list_missing_packages() {
    bash "$TMP_DIR/launch.sh" --list-missing "$@"
}

# ============================
# Main logic
# ============================

# Lists the missing packages. Asks before installing when install_packages exists; prints only otherwise.
offer_missing_packages() {
    local packages status=0
    packages="$(list_missing_packages "$@")" || status=$?
    if (( status == 2 )); then
        log_warn "Cannot check libraries on this distro"
        return 0
    fi
    if (( status != 0 )); then
        log_error "Checking libraries failed (exit ${status})"
        return 1
    fi
    if [[ -z "$packages" ]]; then
        log_info "All needed libraries are installed"
        return 0
    fi
    print_missing "$packages"
    if ! declare -F install_packages >/dev/null; then
        return 0
    fi
    if ask_yes_no "Install these?"; then
        mapfile -t package_list <<< "$packages"
        install_packages "${package_list[@]}"
    else
        log_warn "Skipped: the app may not start until they are installed"
    fi
}

print_missing() {
    local packages="$1" package
    printf 'Missing packages:\n' >&2
    while IFS= read -r package; do
        printf '  %s\n' "$package" >&2
    done <<< "$packages"
}

# Installs the release package for this distro, or the portable tarball when none is published.
install_release() {
    local url="" file
    set_yes_flags
    load_release_list || return 1
    if [[ -n "$PKG_SUFFIX" ]]; then
        url="$(release_asset_url "$PKG_SUFFIX")" || url=""
    fi
    if [[ -z "$url" ]]; then
        log_info "No ${FAMILY} package in the latest release, installing the portable tarball"
        install_tarball
        return
    fi
    offer_missing_packages
    file="${TMP_DIR}/${APP_NAME}${PKG_SUFFIX}"
    download "$url" "$file" || return 1
    install_native_file "$file"
}

install_tarball() {
    local url archive
    load_release_list || return 1
    url="$(release_asset_url "$TARBALL_SUFFIX")" || {
        log_error "No package for this distro in the latest release: ${RELEASES_PAGE}"
        return 1
    }
    archive="${TMP_DIR}/${APP_NAME}-${TARBALL_SUFFIX}"
    download "$url" "$archive" || return 1
    rm -rf "$INSTALL_DIR"
    mkdir -p "$INSTALL_ROOT"
    tar -xzf "$archive" -C "$INSTALL_ROOT"
    write_launcher
    install_desktop_entry
    install_icon
    LWPE_GUI_BIN_DIR="${INSTALL_DIR}/usr/bin" offer_missing_packages --bundled-qt
    warn_if_bin_dir_not_in_path
    log_info "Installed to ${INSTALL_DIR}"
}

# A distro script replaces this to offer more sources.
install_for_distro() {
    install_release
}

# AppRun finds its folder from $0 without resolving links, so a symlink to it breaks; call it by full path.
write_launcher() {
    mkdir -p "$BIN_DIR"
    rm -f "$LAUNCHER"
    printf '#!/bin/sh\nexec "%s/AppRun" "$@"\n' "$INSTALL_DIR" > "$LAUNCHER"
    chmod 755 "$LAUNCHER"
}

install_desktop_entry() {
    mkdir -p "$DESKTOP_DIR"
    sed "s|^Exec=[^ ]*|Exec=${LAUNCHER}|" "${INSTALL_DIR}/${APP_ID}.desktop" > "${DESKTOP_DIR}/${APP_ID}.desktop"
}

install_icon() {
    mkdir -p "$ICON_DIR"
    cp -L "${INSTALL_DIR}/${APP_ID}.png" "$ICON_DIR/${APP_ID}.png"
}

warn_if_bin_dir_not_in_path() {
    case ":${PATH}:" in
        *":${BIN_DIR}:"*) ;;
        *) log_warn "${BIN_DIR} is not in PATH. Add it to your shell profile to start the app from a terminal." ;;
    esac
}

warn_backend_missing() {
    if command -v "$BACKEND_NAME" >/dev/null 2>&1; then
        return 0
    fi
    log_warn "${BACKEND_NAME} is not installed. The app needs it to draw wallpapers:"
    log_warn "  ${BACKEND_FORK_REPO} (pls pick ours 🥺 same dev as this app)"
    log_warn "  ${BACKEND_REPO} (works too)"
}
