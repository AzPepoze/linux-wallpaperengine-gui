#!/usr/bin/env bash
# Builds dist/linux-wallpaperengine-gui-x86_64.AppImage from the built app and backend.
set -euo pipefail

# ============================
# Config
# ============================
# shellcheck source=packaging/shared/lib/appdir.sh
source "$(dirname "${BASH_SOURCE[0]}")/../shared/lib/appdir.sh"
readonly APPDIR="${ROOT_DIR}/build/appimage/AppDir"
readonly OUTPUT="${DIST_DIR}/${APP_ID}-x86_64.AppImage"

# ============================
# Entry point
# ============================
start=${SECONDS}
mkdir -p "${ROOT_DIR}/build/appimage"
cd "${ROOT_DIR}/build/appimage"
LDAI_OUTPUT="${OUTPUT}" build_appdir "${APPDIR}" --output appimage
echo "Built ${OUTPUT} in $((SECONDS - start))s"
