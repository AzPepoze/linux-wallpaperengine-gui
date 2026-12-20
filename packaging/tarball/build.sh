#!/usr/bin/env bash
# Builds dist/linux-wallpaperengine-gui-x86_64.tar.gz: extract it and run ./AppRun.
set -euo pipefail

# ============================
# Config
# ============================
# shellcheck source=packaging/shared/lib/appdir.sh
source "$(dirname "${BASH_SOURCE[0]}")/../shared/lib/appdir.sh"
readonly STAGE_DIR="${ROOT_DIR}/build/tarball"
readonly APPDIR="${STAGE_DIR}/${APP_ID}"
readonly OUTPUT="${DIST_DIR}/${APP_ID}-x86_64.tar.gz"

# ============================
# Entry point
# ============================
start=${SECONDS}
build_appdir "${APPDIR}"
rm -f "${OUTPUT}"
tar -czf "${OUTPUT}" -C "${STAGE_DIR}" "${APP_ID}"
echo "Built ${OUTPUT} in $((SECONDS - start))s"
