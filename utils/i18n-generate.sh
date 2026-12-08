#!/usr/bin/env bash
set -euo pipefail

# ============================
# Config
# ============================

readonly ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly LOCALES_DIR="${ROOT_DIR}/assets/i18n/locales"
readonly EN_DIR="${LOCALES_DIR}/en"
readonly BACKEND_LOCALES_DIR="${ROOT_DIR}/src/backend/internal/i18n/locales"
# Namespaces the Go backend needs at runtime (tray menu, notifications, ...).
readonly BACKEND_NAMESPACES=(tray.json)

readonly JQ_SYNC_FILTER='
def sync($target; $lang):
    if type == "array" then
        if ($target | type) == "array" then $target else . end
    elif type != "object" then
        .
    else
        . as $source
        | reduce ($source | keys_unsorted[]) as $key ({};
            if ($target | type) == "object" and ($target | has($key)) then
                if ($source[$key] | type) == "object" and $source[$key] != null then
                    .[$key] = ($source[$key] | sync($target[$key]; $lang))
                else
                    .[$key] = $target[$key]
                end
            elif ($source[$key] | type) == "string" then
                .[$key] = "[NYT_\($lang | ascii_upcase)] \($source[$key])"
            elif ($source[$key] | type) == "object" and $source[$key] != null then
                .[$key] = ($source[$key] | sync({}; $lang))
            else
                .[$key] = $source[$key]
            end)
    end;
'

# ============================
# Helpers
# ============================

die() {
    printf '%s\n' "$1" >&2
    exit 1
}

sync_locale_file() {
    local lang="$1" file="$2"
    local en_path="${EN_DIR}/${file}"
    local lang_path="${LOCALES_DIR}/${lang}/${file}"
    local target_input output
    target_input="$(mktemp)"
    output="$(mktemp)"
    if [[ -f "${lang_path}" ]]; then
        cp "${lang_path}" "${target_input}"
    else
        printf '{}\n' > "${target_input}"
    fi
    jq --tab --arg lang "${lang}" --slurpfile target "${target_input}" \
        "${JQ_SYNC_FILTER}"'sync($target[0]; $lang)' "${en_path}" > "${output}"
    mv "${output}" "${lang_path}"
    rm -f "${target_input}"
}

mirror_backend_locales() {
    mkdir -p "${BACKEND_LOCALES_DIR}"

    local -a mirrored_langs=()
    local -A is_mirrored=()
    local lang_dir lang file
    for lang_dir in "${LOCALES_DIR}"/*/; do
        [[ -d "${lang_dir}" ]] || continue
        lang="$(basename "${lang_dir}")"
        for file in "${BACKEND_NAMESPACES[@]}"; do
            if [[ -f "${lang_dir}${file}" ]]; then
                mirrored_langs+=("${lang}")
                is_mirrored["${lang}"]=1
                break
            fi
        done
    done

    local existing
    for existing in "${BACKEND_LOCALES_DIR}"/*.json; do
        [[ -e "${existing}" ]] || continue
        lang="$(basename "${existing}" .json)"
        if [[ -z "${is_mirrored[${lang}]+x}" ]]; then
            rm -f "${existing}"
            printf 'Removed extra backend locale: %s\n' "$(basename "${existing}")"
        fi
    done

    local merged target output
    for lang in "${mirrored_langs[@]}"; do
        merged='{}'
        for file in "${BACKEND_NAMESPACES[@]}"; do
            [[ -f "${LOCALES_DIR}/${lang}/${file}" ]] || continue
            merged="$(jq --arg ns "${file%.json}" \
                --slurpfile data "${LOCALES_DIR}/${lang}/${file}" \
                '. + {($ns): $data[0]}' <<< "${merged}")"
        done
        target="${BACKEND_LOCALES_DIR}/${lang}.json"
        output="$(mktemp)"
        jq --tab . <<< "${merged}" > "${output}"
        if [[ -f "${target}" ]] && cmp -s "${output}" "${target}"; then
            rm -f "${output}"
        else
            mv "${output}" "${target}"
            printf 'Synced backend locale: %s.json\n' "${lang}"
        fi
    done
}

# ============================
# Main
# ============================

main() {
    if ! command -v jq > /dev/null 2>&1; then
        die "jq is required but was not found in PATH. Install jq to run i18n-generate.sh."
    fi
    if [[ ! -d "${EN_DIR}" ]]; then
        die "locales/en directory not found: ${EN_DIR}"
    fi

    local -a en_files=()
    local -A is_en_file=()
    local file
    for file in "${EN_DIR}"/*.json; do
        [[ -e "${file}" ]] || continue
        en_files+=("$(basename "${file}")")
        is_en_file["$(basename "${file}")"]=1
    done

    local lang_dir lang
    for lang_dir in "${LOCALES_DIR}"/*/; do
        [[ -d "${lang_dir}" ]] || continue
        lang="$(basename "${lang_dir}")"
        [[ "${lang}" != "en" ]] || continue

        for file in "${lang_dir}"*.json; do
            [[ -e "${file}" ]] || continue
            if [[ -z "${is_en_file[$(basename "${file}")]+x}" ]]; then
                rm -f "${file}"
                printf 'Removed extra file: %s/%s\n' "${lang}" "$(basename "${file}")"
            fi
        done

        for file in "${en_files[@]}"; do
            if [[ -f "${lang_dir}${file}" ]]; then
                sync_locale_file "${lang}" "${file}"
            else
                sync_locale_file "${lang}" "${file}"
                printf 'Created and synced missing file: %s/%s\n' "${lang}" "${file}"
            fi
        done
    done

    mirror_backend_locales
}

main "$@"
