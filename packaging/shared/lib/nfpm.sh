#!/usr/bin/env bash
# Builds dist/ .deb or .rpm packages from the built app with nfpm. Usage: nfpm.sh deb|rpm
set -euo pipefail

# ============================
# Config
# ============================
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly ROOT_DIR
readonly CONFIG="packaging/shared/lib/nfpm.yaml"
readonly DIST_DIR="dist"

# ============================
# Helpers
# ============================
usage() {
    echo "usage: $(basename "$0") deb|rpm" >&2
    exit 1
}

# ============================
# Entry point
# ============================
main() {
    local packager="${1:-}"
    case "${packager}" in
        deb | rpm) ;;
        *) usage ;;
    esac
    local start=${SECONDS}
    cd "${ROOT_DIR}"
    export LWPE_GUI_VERSION="${LWPE_GUI_VERSION:-$(cat VERSION)}"
    mkdir -p "${DIST_DIR}"
    nfpm package --packager "${packager}" --config "${CONFIG}" --target "${DIST_DIR}"
    echo "Built ${packager} package in $((SECONDS - start))s"
}

main "$@"
