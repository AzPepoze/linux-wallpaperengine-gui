#!/usr/bin/env bash
set -euo pipefail

# ============================
# Config
# ============================

readonly ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly VERSION_FILE="${ROOT_DIR}/VERSION"
readonly TAG_PATTERN='^v([0-9]+)\.([0-9]+)\.([0-9]+)$'

# ============================
# Helpers
# ============================

die() {
    printf '%s\n' "$1" >&2
    exit 1
}

usage() {
    printf 'Usage: utils/set-version.sh --mode=main|release [--dry-run]\n' >&2
    exit 1
}

run_git() {
    git -C "${ROOT_DIR}" "$@"
}

release_version_from_tag() {
    local tag="$1"
    if [[ "$tag" =~ $TAG_PATTERN ]]; then
        printf '%s.%s.%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}"
    else
        die "Expected a release tag in the form vX.Y.Z, received: ${tag}"
    fi
}

latest_release_version() {
    local tags tag
    tags="$(run_git tag --merged HEAD --list 'v*' --sort=-version:refname)"
    while IFS= read -r tag; do
        if [[ -n "$tag" && "$tag" =~ $TAG_PATTERN ]]; then
            printf '%s.%s.%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}"
            return 0
        fi
    done <<< "${tags}"
    die "No stable vX.Y.Z release tag is reachable from HEAD."
}

current_commit() {
    local sha="${GITHUB_SHA:-}"
    if [[ -z "${sha}" ]]; then
        sha="$(run_git rev-parse HEAD)"
    fi
    printf '%s\n' "${sha:0:7}"
}

# ============================
# Main
# ============================

main() {
    local mode="" dry_run=0
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --mode=*)
                mode="${1#--mode=}"
                shift
                ;;
            --mode)
                [[ $# -ge 2 ]] || usage
                mode="$2"
                shift 2
                ;;
            --dry-run)
                dry_run=1
                shift
                ;;
            *)
                usage
                ;;
        esac
    done
    if [[ "${mode}" != "main" && "${mode}" != "release" ]]; then
        usage
    fi

    local version
    if [[ "${mode}" == "release" ]]; then
        local tag="${GITHUB_REF_NAME:-}"
        if [[ -z "${tag}" ]]; then
            tag="$(run_git describe --exact-match --tags HEAD)"
        fi
        version="$(release_version_from_tag "${tag}")"
    else
        local base
        base="$(latest_release_version)"
        version="${base}-dev.$(current_commit)"
    fi

    if [[ "${dry_run}" -eq 1 ]]; then
        printf '%s\n' "${version}"
        return 0
    fi

    local current=""
    if [[ -f "${VERSION_FILE}" ]]; then
        current="$(cat "${VERSION_FILE}")"
    fi
    if [[ "${current}" != "${version}" ]]; then
        printf '%s\n' "${version}" > "${VERSION_FILE}"
    fi
    printf 'Set package version to %s\n' "${version}"
}

main "$@"
