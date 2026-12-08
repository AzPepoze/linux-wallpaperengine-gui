#!/usr/bin/env bash
set -euo pipefail

# ============================
# Config
# ============================

readonly ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly BACKEND_DIR="${ROOT_DIR}/src/backend"

want_backend=0
want_qt=0
all_success=1
total_start_ns=0
declare -a result_names=()
declare -a result_statuses=()
declare -a result_durations=()

# ============================
# Helpers
# ============================

now_ns() {
    date +%s%N
}

format_duration() {
    local elapsed_cs=$((($2 - $1) / 10000000))
    printf '%d.%02d' $((elapsed_cs / 100)) $((elapsed_cs % 100))
}

run_step() {
    local name="$1" dir="$2"
    shift 2
    printf '\033[36m▶ Running %s...\033[0m\n' "${name}"

    local start_ns end_ns status=0 duration status_label
    start_ns="$(now_ns)"
    (cd "${dir}" && "$@") || status=$?
    end_ns="$(now_ns)"
    duration="$(format_duration "${start_ns}" "${end_ns}")"

    if [[ "${status}" -eq 0 ]]; then
        printf '\033[32m✔ %s passed in %ss\033[0m\n\n' "${name}" "${duration}"
        status_label="PASS"
    elif [[ "${status}" -eq 2 ]]; then
        printf '\033[33m⚠ %s finished with warnings in %ss\033[0m\n\n' "${name}" "${duration}"
        status_label="WARN"
    else
        printf '\033[31m✘ %s failed in %ss (exit code %s)\033[0m\n\n' "${name}" "${duration}" "${status}"
        status_label="FAIL"
        all_success=0
    fi

    result_names+=("${name}")
    result_statuses+=("${status_label}")
    result_durations+=("${duration}")
}

gofmt_check() {
    local output status=0
    output="$(gofmt -l .)" || status=$?
    if [[ -n "${output}" ]]; then
        printf '%s\n' "${output}"
    fi
    [[ "${status}" -eq 0 && -z "${output}" ]]
}

run_backend() {
    run_step "Backend (Gofmt)" "${BACKEND_DIR}" gofmt_check
    run_step "Backend (Go Vet)" "${BACKEND_DIR}" go vet ./...
    if command -v golangci-lint > /dev/null 2>&1; then
        run_step "Backend (Golangci-lint)" "${BACKEND_DIR}" golangci-lint run
    fi
    run_step "Backend (Go Test)" "${BACKEND_DIR}" go test ./...
}

run_qt() {
    run_step "Qt (xmake Configure)" "${ROOT_DIR}" xmake f -y -m release
    run_step "Qt (xmake Build)" "${ROOT_DIR}" xmake build
    run_step "Qt (xmake Test)" "${ROOT_DIR}" env QT_QPA_PLATFORM=offscreen xmake test
}

print_summary() {
    printf '\033[1m\033[35m=== Summary ===\033[0m\n'
    local i label
    for i in "${!result_names[@]}"; do
        case "${result_statuses[$i]}" in
            PASS) label=$'\033[32mPASS\033[0m' ;;
            WARN) label=$'\033[33mWARN\033[0m' ;;
            *) label=$'\033[31mFAIL\033[0m' ;;
        esac
        printf '%s | %-25s | %ss\n' "${label}" "${result_names[$i]}" "${result_durations[$i]}"
    done
    local total
    total="$(format_duration "${total_start_ns}" "$(now_ns)")"
    printf '\n\033[1mTotal duration: %ss\033[0m\n' "${total}"
}

# ============================
# Main
# ============================

main() {
    local has_args=0
    if [[ $# -gt 0 ]]; then
        has_args=1
    fi
    local arg
    for arg in "$@"; do
        case "${arg}" in
            --backend) want_backend=1 ;;
            --qt) want_qt=1 ;;
        esac
    done
    if [[ "${has_args}" -eq 0 ]]; then
        want_backend=1
        want_qt=1
    fi

    total_start_ns="$(now_ns)"
    printf '\033[1m\033[35m=== Project Diagnostics ===\033[0m\n\n'

    if [[ "${want_backend}" -eq 0 && "${want_qt}" -eq 0 ]]; then
        printf '\033[33mNo tasks selected. Use --backend, --qt, or no flags for all.\033[0m\n'
        return 0
    fi

    if [[ "${want_backend}" -eq 1 ]]; then
        run_backend
    fi
    if [[ "${want_qt}" -eq 1 ]]; then
        run_qt
    fi

    print_summary

    if [[ "${all_success}" -eq 1 ]]; then
        printf '\n\033[42m\033[30m ALL SELECTED CHECKS PASSED \033[0m\n'
        return 0
    fi
    printf '\n\033[41m\033[37m SOME CHECKS FAILED \033[0m\n'
    return 1
}

main "$@"
