#!/usr/bin/env bash
# Starts the tray backend after checking the libraries and Qt parts it needs.
# Installed as /usr/lib/linux-wallpaperengine-gui/launch.sh with deps.tsv next to it.
set -euo pipefail

# ============================
# Config
# ============================

SELF_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
DEPS_FILE="${SELF_DIR}/deps.tsv"
BACKEND="${SELF_DIR}/linux-wallpaperengine-gui"
QT_BINARY="${SELF_DIR}/linux-wallpaperengine-gui-qt"
DEFAULT_QT_PLUGIN_ROOTS="/usr/lib/qt6/plugins:/usr/lib64/qt6/plugins:/usr/lib/x86_64-linux-gnu/qt6/plugins"
DEFAULT_QML_ROOTS="/usr/lib/qt6/qml:/usr/lib64/qt6/qml:/usr/lib/x86_64-linux-gnu/qt6/qml"
DIALOG_TITLE="linux-wallpaperengine-gui"
MISSING_PREFIX="Missing: "
INSTALL_PREFIX="Install: "
OPTIONAL_HEADER="Optional:"
WAYLAND_ROW_ID="qt-wayland"

# Test-only overrides: LWPE_GUI_QT_PLUGIN_ROOTS and LWPE_GUI_QML_ROOTS (colon-separated) replace the default roots.
# LWPE_GUI_SKIP_DEPS_CHECK=1 starts the backend without the check.
# LWPE_GUI_DEPS_CHECK_ONLY=1 exits 0 after a passing check instead of starting the backend.

# ============================
# Types
# ============================

# ROWS holds the tab-separated lines of deps.tsv (no header). Read one with split_row.
ROWS=()
# MISSING_LIBS is the space-separated sonames that ldd reported as "not found".
MISSING_LIBS=""
# FAMILY is arch, debian, fedora, opensuse, or empty when the distro is unknown.
FAMILY=""
MISSING_REQUIRED=()
MISSING_OPTIONAL=()

# ============================
# Helpers
# ============================

load_rows() {
    mapfile -t ROWS < <(tail -n +2 "$DEPS_FILE")
}

# Sets id, kind, probe, needed, required, arch, debian, fedora, opensuse from row $1.
split_row() {
    IFS=$'\t' read -r id kind probe needed required arch debian fedora opensuse <<< "${ROWS[$1]}"
}

family_of_word() {
    case "$1" in
        arch | cachyos | manjaro | endeavouros) echo arch ;;
        debian | ubuntu) echo debian ;;
        fedora | rhel) echo fedora ;;
        suse | opensuse*) echo opensuse ;;
        *) echo "" ;;
    esac
}

# Reads ID then ID_LIKE from os-release and returns the first known family.
detect_family() {
    local words word family
    words="$( (. /etc/os-release && echo "${ID:-} ${ID_LIKE:-}") 2>/dev/null || true)"
    for word in $words; do
        family="$(family_of_word "$word")"
        if [[ -n "$family" ]]; then
            echo "$family"
            return 0
        fi
    done
    echo ""
}

# Prints the sonames that ldd cannot find for one binary.
ldd_missing() {
    { ldd "$1" 2>/dev/null || true; } | awk '/=> not found/ { print $1 }'
}

collect_missing_libs() {
    MISSING_LIBS="$( { ldd_missing "$BACKEND"; ldd_missing "$QT_BINARY"; } | tr '\n' ' ')"
}

is_wayland_session() {
    [[ "${XDG_SESSION_TYPE:-}" == wayland || -n "${WAYLAND_DISPLAY:-}" ]]
}

# True when the relative path exists under one of the colon-separated roots.
exists_in_roots() {
    local roots="$1" relative="$2" root
    local -a root_list
    IFS=: read -ra root_list <<< "$roots"
    for root in "${root_list[@]}"; do
        if [[ -e "${root}/${relative}" ]]; then
            return 0
        fi
    done
    return 1
}

qt_plugin_roots() {
    echo "${LWPE_GUI_QT_PLUGIN_ROOTS:-$DEFAULT_QT_PLUGIN_ROOTS}"
}

qml_roots() {
    echo "${LWPE_GUI_QML_ROOTS:-$DEFAULT_QML_ROOTS}"
}

# True when the row is missing on this system. Build rows are not checked here.
is_row_missing() {
    case "$kind" in
        lib)
            [[ " ${MISSING_LIBS} " == *" ${probe} "* ]]
            ;;
        qtplugin)
            if [[ "$id" == "$WAYLAND_ROW_ID" ]] && ! is_wayland_session; then
                return 1
            fi
            ! exists_in_roots "$(qt_plugin_roots)" "$probe"
            ;;
        qml)
            ! exists_in_roots "$(qml_roots)" "$probe"
            ;;
        cmd)
            ! command -v "$probe" >/dev/null 2>&1
            ;;
        *)
            return 1
            ;;
    esac
}

collect_missing() {
    local index
    for index in "${!ROWS[@]}"; do
        split_row "$index"
        if is_row_missing; then
            if [[ "$required" == yes ]]; then
                MISSING_REQUIRED+=("$index")
            else
                MISSING_OPTIONAL+=("$index")
            fi
        fi
    done
}

# Prints the Missing line and the Install line(s) for one row.
format_item() {
    split_row "$1"
    printf '%s%s (%s)\n' "$MISSING_PREFIX" "$needed" "$probe"
    case "$FAMILY" in
        arch) printf '%s%s\n' "$INSTALL_PREFIX" "$arch" ;;
        debian) printf '%s%s\n' "$INSTALL_PREFIX" "$debian" ;;
        fedora) printf '%s%s\n' "$INSTALL_PREFIX" "$fedora" ;;
        opensuse) printf '%s%s\n' "$INSTALL_PREFIX" "$opensuse" ;;
        *)
            printf 'Arch: %s\n' "$arch"
            printf 'Debian/Ubuntu: %s\n' "$debian"
            printf 'Fedora: %s\n' "$fedora"
            printf 'openSUSE: %s\n' "$opensuse"
            ;;
    esac
}

# Required items first, then the optional ones under one header.
build_message() {
    local index
    for index in "${MISSING_REQUIRED[@]}"; do
        format_item "$index"
    done
    if (( ${#MISSING_OPTIONAL[@]} > 0 )); then
        echo "$OPTIONAL_HEADER"
        for index in "${MISSING_OPTIONAL[@]}"; do
            format_item "$index"
        done
    fi
}

show_message() {
    local message="$1"
    if command -v zenity >/dev/null 2>&1; then
        zenity --error --title "$DIALOG_TITLE" --text "$message" || true
    elif command -v kdialog >/dev/null 2>&1; then
        kdialog --error "$message" --title "$DIALOG_TITLE" || true
    elif command -v notify-send >/dev/null 2>&1; then
        notify-send --urgency=critical "$DIALOG_TITLE" "$message" || true
    fi
}

# ============================
# Main logic
# ============================

report_missing() {
    local message
    message="$(build_message)"
    printf '%s\n' "$message" >&2
    show_message "$message"
    exit 1
}

check_requirements() {
    load_rows
    FAMILY="$(detect_family)"
    collect_missing_libs
    collect_missing
    if (( ${#MISSING_REQUIRED[@]} > 0 )); then
        report_missing
    fi
}

start_backend() {
    exec "$BACKEND" "$@"
}

# ============================
# Entry point
# ============================

main() {
    if [[ "${LWPE_GUI_SKIP_DEPS_CHECK:-}" == 1 ]]; then
        start_backend "$@"
    fi
    check_requirements
    if [[ "${LWPE_GUI_DEPS_CHECK_ONLY:-}" == 1 ]]; then
        exit 0
    fi
    start_backend "$@"
}

main "$@"
