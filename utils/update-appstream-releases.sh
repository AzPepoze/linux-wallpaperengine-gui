#!/usr/bin/env bash
set -euo pipefail

# ============================
# Config
# ============================

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT_DIR
readonly METADATA_REL="packaging/shared/assets/io.github.AzPepoze.linux-wallpaperengine-gui.metainfo.xml"
readonly METADATA_PATH="${ROOT_DIR}/${METADATA_REL}"
readonly MAX_RELEASES=3

tmp_file=""

# ============================
# Helpers
# ============================

die() {
    printf '%s\n' "$1" >&2
    exit 1
}

cleanup() {
    if [[ -n "${tmp_file}" ]]; then
        rm -f "${tmp_file}"
    fi
}

# ============================
# Main
# ============================

main() {
    local version="" date=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --version=*)
                version="${1#--version=}"
                shift
                ;;
            --version)
                [[ $# -ge 2 ]] || die "Missing required argument: --version"
                version="$2"
                shift 2
                ;;
            --date=*)
                date="${1#--date=}"
                shift
                ;;
            --date)
                [[ $# -ge 2 ]] || die "Missing required argument: --date"
                date="$2"
                shift 2
                ;;
            *)
                shift
                ;;
        esac
    done
    [[ -n "${version}" ]] || die "Missing required argument: --version"
    [[ -n "${date}" ]] || die "Missing required argument: --date"

    version="${version#v}"
    if [[ ! "${version}" =~ ^[0-9A-Za-z.+_-]+$ ]]; then
        die "Invalid release version: ${version}"
    fi
    if [[ ! "${date}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        die "Invalid release date: ${date}"
    fi

    if [[ ! -f "${METADATA_PATH}" ]]; then
        die "Metadata file not found: ${METADATA_REL}"
    fi
    if ! grep -q '<releases>' "${METADATA_PATH}" || ! grep -q '</releases>' "${METADATA_PATH}"; then
        die "Could not find <releases> in ${METADATA_REL}"
    fi

    local existing
    existing="$(
        awk '/<releases>/ { in_block = 1 } /<\/releases>/ { print; in_block = 0; next } in_block { print }' "${METADATA_PATH}" \
            | sed -nE 's/.*<release[[:space:]]+version="([^"]+)"[[:space:]]+date="([^"]+)".*/\1\t\2/p'
    )"

    local releases_block="<releases>"$'\n'"    <release version=\"${version}\" date=\"${date}\"/>"
    local kept=0 rel_version rel_date
    if [[ -n "${existing}" ]]; then
        while IFS=$'\t' read -r rel_version rel_date; do
            [[ "${rel_version}" != "${version}" ]] || continue
            [[ "${kept}" -lt $((MAX_RELEASES - 1)) ]] || break
            releases_block+=$'\n'"    <release version=\"${rel_version}\" date=\"${rel_date}\"/>"
            kept=$((kept + 1))
        done <<< "${existing}"
    fi
    releases_block+=$'\n'"  </releases>"

    tmp_file="$(mktemp)"
    trap cleanup EXIT
    export LWPE_GUI_RELEASES_BLOCK="${releases_block}"
    awk '
        BEGIN { replacement = ENVIRON["LWPE_GUI_RELEASES_BLOCK"]; in_block = 0; done = 0 }
        /<releases>/ {
            if (!done) {
                printf "%s%s\n", substr($0, 1, index($0, "<releases>") - 1), replacement
                done = 1
                in_block = ($0 ~ /<\/releases>/) ? 0 : 1
                if (!in_block) {
                    rest = substr($0, index($0, "</releases>") + 12)
                    if (rest != "") print rest
                }
                next
            }
        }
        in_block && /<\/releases>/ {
            in_block = 0
            rest = substr($0, index($0, "</releases>") + 12)
            if (rest != "") print rest
            next
        }
        in_block { next }
        { print }
    ' "${METADATA_PATH}" > "${tmp_file}"
    cat "${tmp_file}" > "${METADATA_PATH}"

    printf 'Updated AppStream releases with %s (%s)\n' "${version}" "${date}"
}

main "$@"
