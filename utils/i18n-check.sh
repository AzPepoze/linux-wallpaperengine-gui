#!/usr/bin/env bash
set -euo pipefail

# ============================
# Config
# ============================

readonly ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly LOCALES_DIR="${ROOT_DIR}/assets/i18n/locales"
readonly EN_DIR="${LOCALES_DIR}/en"
readonly JQ_LEAVES_FILTER='
def leaves($p):
    if type == "object" then
        if length == 0 then []
        else (to_entries | map(.key as $k | (.value | leaves($p + [$k]))) | add // [])
        end
    else [$p] end;
'
readonly JQ_KEYS_FILTER="${JQ_LEAVES_FILTER}"'leaves([])[] | join(".")'
readonly JQ_NYT_FILTER="${JQ_LEAVES_FILTER}"'leaves([])[] as $path | select(getpath($path) | type == "string" and startswith("[NYT_")) | $path | join(".")'

# ============================
# Helpers
# ============================

die() {
    printf '%s\n' "$1" >&2
    exit 1
}

validate_json() {
    if ! jq -e . "$1" > /dev/null; then
        die "Failed to parse JSON: $1"
    fi
}

collect_keys() {
    local file="$1" namespace="$2"
    local -n keys_ref="$3"
    local -n order_ref="$4"
    local key
    while IFS= read -r key; do
        if [[ -z "${keys_ref[${namespace}.${key}]+x}" ]]; then
            order_ref+=("${namespace}.${key}")
        fi
        keys_ref["${namespace}.${key}"]=1
    done < <(jq -r "${JQ_KEYS_FILTER}" "${file}")
}

collect_nyt_keys() {
    local file="$1" namespace="$2"
    local -n keys_ref="$3"
    local key
    while IFS= read -r key; do
        keys_ref["${namespace}.${key}"]=1
    done < <(jq -r "${JQ_NYT_FILTER}" "${file}")
}

# ============================
# Main
# ============================

main() {
    if ! command -v jq > /dev/null 2>&1; then
        die "jq is required but was not found in PATH. Install jq to run i18n-check.sh."
    fi
    if [[ ! -d "${EN_DIR}" ]]; then
        die "locales/en directory not found: ${EN_DIR}"
    fi

    declare -A en_keys=()
    declare -a en_key_order=()
    local file namespace
    for file in "${EN_DIR}"/*.json; do
        [[ -e "${file}" ]] || continue
        validate_json "${file}"
        namespace="$(basename "${file}" .json)"
        collect_keys "${file}" "${namespace}" en_keys en_key_order
    done

    declare -A locale_keys=()
    declare -A locale_nyt_keys=()
    local has_missing=0
    local locale_dir locale key
    for locale_dir in "${LOCALES_DIR}"/*/; do
        [[ -d "${locale_dir}" ]] || continue
        locale="$(basename "${locale_dir}")"
        [[ "${locale}" != "en" ]] || continue

        locale_keys=()
        locale_nyt_keys=()
        for file in "${locale_dir}"*.json; do
            [[ -e "${file}" ]] || continue
            validate_json "${file}"
            namespace="$(basename "${file}" .json)"
            local -a discarded_order=()
            collect_keys "${file}" "${namespace}" locale_keys discarded_order
            collect_nyt_keys "${file}" "${namespace}" locale_nyt_keys
        done

        local -a missing=()
        for key in "${en_key_order[@]}"; do
            if [[ -z "${locale_keys[${key}]+x}" || -n "${locale_nyt_keys[${key}]+x}" ]]; then
                missing+=("${key}")
            fi
        done

        if [[ ${#missing[@]} -gt 0 ]]; then
            printf '\nLocale %s is missing %d keys:\n' "'${locale}'" "${#missing[@]}"
            printf '  - %s\n' "${missing[@]}"
            has_missing=1
        else
            printf '\nLocale %s is up to date!\n' "'${locale}'"
        fi
    done

    if [[ "${has_missing}" -eq 1 ]]; then
        printf '\n\033[33mNote: Missing/Not Yet Translated keys are treated as warnings and will fallback to English.\033[0m\n'
        return 2
    fi
    return 0
}

main "$@"
