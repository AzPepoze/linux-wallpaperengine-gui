#!/usr/bin/env bash
# Publishes packaging/arch/aur/<package-name>/PKGBUILD to the AUR.
# Usage: publish.sh <package-name> <version> [--pkgrel <n>] [--dry-run] [--skip-checksums]
#   --pkgrel <n>   package revision, for a fix to the package files of a version that is already out (default 1)
set -euo pipefail
SECONDS=0

# ============================
# Config
# ============================
AUR_HOST=aur.archlinux.org
AUR_BRANCH=master
BUILDER_USER=builder
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUR_DIR="${SCRIPT_DIR}/aur"

# ============================
# Helpers
# ============================
log() {
    local level="$1"
    shift
    printf '%s [%s] %s\n' "$(date +%H:%M:%S)" "${level}" "$*" >&2
}

log_info() {
    log INFO "$@"
}

log_warn() {
    log WARN "$@"
}

die() {
    log ERROR "$*"
    exit 1
}

cleanup() {
    if [[ -n "${WORK_DIR:-}" ]]; then
        rm -rf "${WORK_DIR}"
    fi
    log_info "wall time: ${SECONDS}s"
}

run_as_builder() {
    if (( EUID == 0 )); then
        runuser -u "${BUILDER_USER}" -- env HOME="/home/${BUILDER_USER}" "$@"
    else
        "$@"
    fi
}

# ============================
# Input checks
# ============================
parse_args() {
    if (( $# < 2 )); then
        die "usage: publish.sh <package-name> <version> [--pkgrel <n>] [--dry-run] [--skip-checksums]"
    fi
    PACKAGE_NAME="$1"
    VERSION="$2"
    shift 2
    DRY_RUN=0
    SKIP_CHECKSUMS=0
    PKGREL=1
    while (( $# > 0 )); do
        case "$1" in
            --dry-run) DRY_RUN=1 ;;
            --skip-checksums) SKIP_CHECKSUMS=1 ;;
            --pkgrel)
                PKGREL="${2:-}"
                shift
                ;;
            *) die "unknown argument: $1" ;;
        esac
        shift
    done
    if [[ ! "${PKGREL}" =~ ^[1-9][0-9]*$ ]]; then
        die "--pkgrel must be a whole number from 1, got: ${PKGREL}"
    fi
    if (( SKIP_CHECKSUMS == 1 && DRY_RUN == 0 )); then
        die "--skip-checksums only works with --dry-run"
    fi
}

check_inputs() {
    if [[ ! -f "${AUR_DIR}/${PACKAGE_NAME}/PKGBUILD" ]]; then
        die "no PKGBUILD for ${PACKAGE_NAME} in packaging/arch/aur"
    fi
    if [[ ! "${VERSION}" =~ ^[0-9][0-9A-Za-z.]*$ ]]; then
        die "version must look like 0.7.0, got: ${VERSION}"
    fi
    check_tools
    if (( DRY_RUN == 0 )) && [[ -z "${AUR_SSH_PRIVATE_KEY:-}" ]]; then
        die "AUR_SSH_PRIVATE_KEY is not set, it holds the SSH private key for the AUR account"
    fi
}

check_tools() {
    local tool
    for tool in makepkg updpkgsums; do
        if ! command -v "${tool}" >/dev/null 2>&1; then
            die "${tool} is missing, install pacman-contrib"
        fi
    done
}

# ============================
# Release files
# ============================
setup_work_dir() {
    WORK_DIR="$(mktemp -d)"
    STAGE_DIR="${WORK_DIR}/stage"
    RELEASE_DIR="${WORK_DIR}/release"
    mkdir -p "${STAGE_DIR}" "${RELEASE_DIR}"
}

copy_package_files() {
    cp "${AUR_DIR}/${PACKAGE_NAME}/PKGBUILD" "${STAGE_DIR}/"
}

prepare_builder_user() {
    if (( EUID != 0 )); then
        return 0
    fi
    if ! id -u "${BUILDER_USER}" >/dev/null 2>&1; then
        useradd --create-home "${BUILDER_USER}"
    fi
    chown -R "${BUILDER_USER}" "${WORK_DIR}"
}

set_version() {
    sed -i "s/^pkgver=.*/pkgver=${VERSION}/" "${STAGE_DIR}/PKGBUILD"
}

set_pkgrel() {
    sed -i "s/^pkgrel=.*/pkgrel=${PKGREL}/" "${STAGE_DIR}/PKGBUILD"
}

update_checksums() {
    if (( SKIP_CHECKSUMS == 1 )); then
        log_warn "checksums skipped with --skip-checksums, sha256sums stays SKIP"
        return 0
    fi
    (cd "${STAGE_DIR}" && run_as_builder updpkgsums)
}

write_srcinfo() {
    (cd "${STAGE_DIR}" && run_as_builder makepkg --printsrcinfo) > "${STAGE_DIR}/.SRCINFO"
}

prepare_release_files() {
    copy_package_files
    prepare_builder_user
    set_pkgrel
    if [[ "${PACKAGE_NAME}" != *-git ]]; then
        set_version
        update_checksums
    fi
    write_srcinfo
    cp "${STAGE_DIR}"/{PKGBUILD,.SRCINFO} "${RELEASE_DIR}/"
}

# ============================
# Dry run
# ============================
show_dry_run_diff() {
    local empty="${WORK_DIR}/empty"
    local status=0
    mkdir -p "${empty}"
    diff -ruN "${empty}" "${RELEASE_DIR}" || status=$?
    if (( status > 1 )); then
        die "diff failed with status ${status}"
    fi
}

# ============================
# Publish
# ============================
setup_ssh() {
    local ssh_dir="${WORK_DIR}/ssh"
    local key_file="${ssh_dir}/aur_key"
    mkdir -m 700 "${ssh_dir}"
    printf '%s\n' "${AUR_SSH_PRIVATE_KEY}" > "${key_file}"
    chmod 600 "${key_file}"
    ssh-keyscan "${AUR_HOST}" >> "${ssh_dir}/known_hosts" 2>/dev/null || die "ssh-keyscan failed for ${AUR_HOST}"
    export GIT_SSH_COMMAND="ssh -i ${key_file} -o IdentitiesOnly=yes -o UserKnownHostsFile=${ssh_dir}/known_hosts"
}

clone_aur_repo() {
    REPO_DIR="${WORK_DIR}/aur-repo"
    git clone "ssh://aur@${AUR_HOST}/${PACKAGE_NAME}.git" "${REPO_DIR}"
}

copy_release_into_repo() {
    git -C "${REPO_DIR}" rm -rq --ignore-unmatch .
    cp "${RELEASE_DIR}"/{PKGBUILD,.SRCINFO} "${REPO_DIR}/"
}

commit_and_push() {
    local author_name="${AUR_GIT_NAME:-github-actions}"
    local author_email="${AUR_GIT_EMAIL:-github-actions@users.noreply.github.com}"
    cd "${REPO_DIR}"
    if [[ -z "$(git status --porcelain)" ]]; then
        log_info "no change for ${PACKAGE_NAME}"
        exit 0
    fi
    git add PKGBUILD .SRCINFO
    git -c "user.name=${author_name}" -c "user.email=${author_email}" commit -m "Update to ${VERSION}-${PKGREL}"
    git push origin "HEAD:${AUR_BRANCH}"
}

publish_to_aur() {
    setup_ssh
    clone_aur_repo
    copy_release_into_repo
    commit_and_push
}

# ============================
# Entry point
# ============================
main() {
    trap cleanup EXIT
    parse_args "$@"
    check_inputs
    setup_work_dir
    prepare_release_files
    if (( DRY_RUN == 1 )); then
        show_dry_run_diff
    else
        publish_to_aur
    fi
}

main "$@"
