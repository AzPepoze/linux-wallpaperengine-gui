#!/usr/bin/env bash
# Adds a release to the AppStream file, then commits and pushes it to dev. Run on a checkout of dev.
# Usage: packaging/shared/ci/publish-appstream-release.sh <tag> <date> [--dry-run]
set -euo pipefail

readonly ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly METADATA='packaging/shared/assets/io.github.AzPepoze.linux-wallpaperengine-gui.metainfo.xml'
readonly BOT_NAME='github-actions[bot]'
readonly BOT_EMAIL='41898282+github-actions[bot]@users.noreply.github.com'

push_to_dev() {
    local tag="$1"
    git add "${METADATA}"
    git -c "user.name=${BOT_NAME}" -c "user.email=${BOT_EMAIL}" commit -m "chore: update AppStream releases for ${tag}"
    git -c "user.name=${BOT_NAME}" -c "user.email=${BOT_EMAIL}" pull --rebase origin dev
    git push origin HEAD:dev
}

main() {
    local tag="$1" date="$2"
    cd "${ROOT_DIR}"
    bash utils/update-appstream-releases.sh --version "${tag}" --date "${date}"
    if git diff --quiet -- "${METADATA}" || [[ "${3:-}" == '--dry-run' ]]; then
        return 0
    fi
    push_to_dev "${tag}"
}

main "$@"
