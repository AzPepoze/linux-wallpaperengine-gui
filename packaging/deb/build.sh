#!/usr/bin/env bash
# Builds dist/*.deb from the built app with packaging/shared/lib/nfpm.sh.
set -euo pipefail

# ============================
# Entry point
# ============================
main() {
    bash "$(dirname "${BASH_SOURCE[0]}")/../shared/lib/nfpm.sh" deb
}

main "$@"
