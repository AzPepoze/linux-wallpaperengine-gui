#!/usr/bin/env bash
# Builds the Go tray app and the Qt window in release mode.
# Usage: packaging/shared/ci/build-app.sh
set -euo pipefail

readonly ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"

build_backend() {
    mkdir -p "${ROOT_DIR}/build/backend"
    (cd "${ROOT_DIR}/src/backend" && go build -o "${ROOT_DIR}/build/backend/linux-wallpaperengine-gui" main.go)
}

build_qt_ui() {
    cd "${ROOT_DIR}"
    xmake f -y -m release
    xmake build linux-wallpaperengine-gui-qt
}

build_backend
build_qt_ui
