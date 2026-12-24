#!/usr/bin/env bash
# Builds dist/*.rpm from the built app with packaging/shared/lib/nfpm.sh.
set -euo pipefail

# ============================
# Entry point
# ============================
main() {
    bash "$(dirname "${BASH_SOURCE[0]}")/../shared/lib/nfpm.sh" rpm
}

main "$@"
