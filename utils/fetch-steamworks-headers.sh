#!/usr/bin/env bash
# Fetches Valve's Steamworks C/C++ headers from the steamworks-sys crate at build time.
# Headers are extracted to build/third_party/steamworks/steam/ and are never committed.
set -euo pipefail

readonly CRATE_VERSION="0.12.2"
readonly CRATE_SHA256="42862065c9e685d08cc3d9f6c609d4b46bd9684ec7e9420688eb979213469582"
readonly CRATE_URL="https://static.crates.io/crates/steamworks-sys/steamworks-sys-${CRATE_VERSION}.crate"
readonly CRATE_HEADER_DIR="steamworks-sys-${CRATE_VERSION}/lib/steam/public/steam"

readonly ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly OUT_DIR="${ROOT_DIR}/build/third_party/steamworks"
readonly STAMP_FILE="${OUT_DIR}/.crate-version"

if [[ -f "${STAMP_FILE}" && "$(cat "${STAMP_FILE}")" == "${CRATE_VERSION}" && -f "${OUT_DIR}/steam/steam_api_flat.h" ]]; then
    echo "Steamworks headers ${CRATE_VERSION} already present in ${OUT_DIR}/steam"
    exit 0
fi

work_dir="$(mktemp -d)"
trap 'rm -rf "${work_dir}"' EXIT

crate_file="${work_dir}/steamworks-sys-${CRATE_VERSION}.crate"
curl --fail --silent --show-error --location --max-time 120 --output "${crate_file}" "${CRATE_URL}"

actual_sha256="$(sha256sum "${crate_file}" | cut -d' ' -f1)"
if [[ "${actual_sha256}" != "${CRATE_SHA256}" ]]; then
    echo "sha256 mismatch for steamworks-sys ${CRATE_VERSION}: expected ${CRATE_SHA256}, got ${actual_sha256}" >&2
    exit 1
fi

extract_dir="${work_dir}/extract"
mkdir -p "${extract_dir}"
tar -xzf "${crate_file}" -C "${extract_dir}" --wildcards "${CRATE_HEADER_DIR}/*.h"

rm -rf "${OUT_DIR}"
mkdir -p "${OUT_DIR}/steam"
cp "${extract_dir}/${CRATE_HEADER_DIR}/"*.h "${OUT_DIR}/steam/"
printf '%s\n' "${CRATE_VERSION}" > "${STAMP_FILE}"

echo "Extracted Steamworks headers ${CRATE_VERSION} to ${OUT_DIR}/steam"
