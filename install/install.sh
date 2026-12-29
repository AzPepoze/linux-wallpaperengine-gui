#!/usr/bin/env bash
# One-line installer: curl -fsSL https://raw.githubusercontent.com/AzPepoze/linux-wallpaperengine-gui/main/install/install.sh | bash
set -euo pipefail

# ============================
# Config
# ============================

BASE_URL="${LWPE_GUI_INSTALL_BASE_URL:-https://raw.githubusercontent.com/AzPepoze/linux-wallpaperengine-gui/main}"
REQUIRED_TOOLS=(curl tar sha256sum)
SUPPORTED_ARCH="x86_64"
FAMILY=""
TMP_DIR=""

# ============================
# Helpers
# ============================

# Runs before common.sh is downloaded, so it prints the same prefix itself.
fail() {
    echo "lwpe-gui-install: error: $*" >&2
    exit 1
}

require_tools() {
    local tool missing=()
    for tool in "${REQUIRED_TOOLS[@]}"; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            missing+=("$tool")
        fi
    done
    if (( ${#missing[@]} > 0 )); then
        fail "Missing tools: ${missing[*]}. Install them with your package manager and run this again."
    fi
}

require_supported_arch() {
    if [[ "$(uname -m)" != "$SUPPORTED_ARCH" ]]; then
        fail "Only x86_64 builds are published"
    fi
}

make_temp_dir() {
    TMP_DIR="$(mktemp -d)"
    trap 'rm -rf "$TMP_DIR"' EXIT
}

fetch_file() {
    local url="$1" dest="$2"
    curl -fsSL -o "$dest" "$url"
}

fetch_installer_files() {
    fetch_file "${BASE_URL}/install/common.sh" "${TMP_DIR}/common.sh"
    fetch_file "${BASE_URL}/packaging/shared/lib/launch.sh" "${TMP_DIR}/launch.sh"
    fetch_file "${BASE_URL}/src/backend/internal/platform/requirements/deps.tsv" "${TMP_DIR}/deps.tsv"
}

# ============================
# Main logic
# ============================

load_common() {
    # shellcheck source=/dev/null
    source "${TMP_DIR}/common.sh"
}

detect_family() {
    FAMILY="$(bash "${TMP_DIR}/launch.sh" --family)"
}

install_for_family() {
    local distro_script="${TMP_DIR}/distro.sh"
    if [[ -z "$FAMILY" ]]; then
        log_info "Unknown distro, installing the portable tarball"
        install_tarball
        return 0
    fi
    fetch_file "${BASE_URL}/install/${FAMILY}/install.sh" "$distro_script"
    # shellcheck source=/dev/null
    source "$distro_script"
    install_for_distro
}

# ============================
# Entry point
# ============================

main() {
    require_tools
    require_supported_arch
    make_temp_dir
    fetch_installer_files
    load_common
    detect_family
    install_for_family
    warn_backend_missing
}

main "$@"
