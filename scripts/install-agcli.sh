#!/usr/bin/env bash
# Copyright (c) 2026 aglow contributors.
# SPDX-License-Identifier: Apache-2.0
#
# One-click installer for agcli (Aglow Sandbox CLI).

set -euo pipefail

DEFAULT_BASE_URL="https://github.com/AglowOrg/aglow/releases"
VERSION="${AGLOW_CLI_VERSION:-latest}"
BASE_URL="${AGLOW_DOWNLOAD_BASE_URL:-${DEFAULT_BASE_URL}}"
INSTALL_DIR="${AGLOW_INSTALL_DIR:-${HOME}/.local/bin}"
AUTH="${AGLOW_REGISTRY_AUTH:-}"
VERIFY_CHECKSUM=1

usage() {
  cat <<'EOF'
Usage: install-agcli.sh [options]

Options:
  --version <x.y.z|latest>  agcli version to install (default: latest; env: AGLOW_CLI_VERSION)
  --base-url <url>          Download base URL (env: AGLOW_DOWNLOAD_BASE_URL)
  --install-dir <dir>       Target directory (default: ~/.local/bin; env: AGLOW_INSTALL_DIR)
  --auth <user:token>       Optional Basic auth credentials (env: AGLOW_REGISTRY_AUTH)
  --no-verify               Skip SHA256SUMS.txt checksum verification
  -h, --help                Show this help message

Examples:
  curl -fsSL https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.sh | bash
  bash install-agcli.sh --version 0.6.4 --install-dir /usr/local/bin
  bash install-agcli.sh --base-url https://mirror.example.com/agcli --version latest
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --version)
      [ "$#" -ge 2 ] || { echo "error: --version requires a value" >&2; exit 2; }
      VERSION="$2"
      shift 2
      ;;
    --version=*)
      VERSION="${1#*=}"
      shift
      ;;
    --base-url)
      [ "$#" -ge 2 ] || { echo "error: --base-url requires a value" >&2; exit 2; }
      BASE_URL="$2"
      shift 2
      ;;
    --base-url=*)
      BASE_URL="${1#*=}"
      shift
      ;;
    --install-dir)
      [ "$#" -ge 2 ] || { echo "error: --install-dir requires a value" >&2; exit 2; }
      INSTALL_DIR="$2"
      shift 2
      ;;
    --install-dir=*)
      INSTALL_DIR="${1#*=}"
      shift
      ;;
    --auth)
      [ "$#" -ge 2 ] || { echo "error: --auth requires a value" >&2; exit 2; }
      AUTH="$2"
      shift 2
      ;;
    --auth=*)
      AUTH="${1#*=}"
      shift
      ;;
    --no-verify)
      VERIFY_CHECKSUM=0
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

BASE_URL="${BASE_URL%/}"

detect_os() {
  local raw
  raw="$(uname -s)"
  case "${raw}" in
    Linux) echo "linux" ;;
    Darwin) echo "darwin" ;;
    *)
      echo "error: unsupported OS '${raw}' (supported: Linux, Darwin; use install-agcli.ps1 on Windows)" >&2
      exit 1
      ;;
  esac
}

detect_arch() {
  local raw
  raw="$(uname -m)"
  case "${raw}" in
    x86_64|amd64) echo "amd64" ;;
    aarch64|arm64) echo "arm64" ;;
    *)
      echo "error: unsupported architecture '${raw}' (supported: amd64, arm64)" >&2
      exit 1
      ;;
  esac
}

download() {
  local url="$1"
  local dest="$2"
  local http_code
  local curl_args=(-sSL --connect-timeout 15 --max-time 300 -o "${dest}" -w "%{http_code}")
  if [ -n "${AUTH}" ]; then
    curl_args+=(-u "${AUTH}")
  fi
  if ! http_code="$(curl "${curl_args[@]}" "${url}")"; then
    echo "error: failed to download ${url}" >&2
    return 1
  fi
  if [ "${http_code}" = "401" ] || [ "${http_code}" = "403" ]; then
    echo "error: download denied (HTTP ${http_code}) for ${url}." >&2
    echo "hint: pass --auth <user:token> or set AGLOW_REGISTRY_AUTH if this mirror requires authentication, or specify a public mirror via --base-url." >&2
    return 1
  fi
  if [ "${http_code}" -lt 200 ] || [ "${http_code}" -ge 300 ]; then
    echo "error: download failed (HTTP ${http_code}) for ${url}" >&2
    return 1
  fi
  return 0
}

sha256_file() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${file}" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "${file}" | awk '{print $1}'
  else
    echo "error: neither sha256sum nor shasum is available to verify checksum (pass --no-verify to bypass)" >&2
    exit 1
  fi
}

OS="$(detect_os)"
ARCH="$(detect_arch)"
ASSET="agcli-${OS}-${ARCH}"

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

case "${BASE_URL}" in
  */releases)
    LATEST_VERSION_URL="${BASE_URL}/latest/download/VERSION"
    ;;
  *)
    LATEST_VERSION_URL="${BASE_URL}/latest/VERSION"
    ;;
esac

if [ "${VERSION}" = "latest" ]; then
  VERSION_FILE="${TMP_DIR}/VERSION"
  echo "Resolving latest agcli version from ${LATEST_VERSION_URL} ..."
  download "${LATEST_VERSION_URL}" "${VERSION_FILE}"
  VERSION="$(tr -d '[:space:]' < "${VERSION_FILE}")"
fi

if ! printf '%s' "${VERSION}" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$'; then
  echo "error: invalid semver version '${VERSION}'" >&2
  exit 1
fi

case "${BASE_URL}" in
  */releases)
    BIN_URL="${BASE_URL}/download/v${VERSION}/${ASSET}"
    SUMS_URL="${BASE_URL}/download/v${VERSION}/SHA256SUMS.txt"
    ;;
  *)
    BIN_URL="${BASE_URL}/${VERSION}/${ASSET}"
    SUMS_URL="${BASE_URL}/${VERSION}/SHA256SUMS.txt"
    ;;
esac
TMP_BIN="${TMP_DIR}/${ASSET}"

echo "Downloading ${ASSET} (version ${VERSION}) ..."
download "${BIN_URL}" "${TMP_BIN}"

if [ "${VERIFY_CHECKSUM}" -eq 1 ]; then
  TMP_SUMS="${TMP_DIR}/SHA256SUMS.txt"
  echo "Verifying SHA256 checksum ..."
  download "${SUMS_URL}" "${TMP_SUMS}"
  EXPECTED="$(awk -v target="${ASSET}" '{
    name = $2
    sub(/^\*/, "", name)
    sub(/^\.\//, "", name)
    if (name == target) {
      print tolower($1)
      exit
    }
  }' "${TMP_SUMS}")"
  if [ -z "${EXPECTED}" ]; then
    echo "error: checksum entry for '${ASSET}' not found in SHA256SUMS.txt" >&2
    exit 1
  fi
  ACTUAL="$(sha256_file "${TMP_BIN}" | tr '[:upper:]' '[:lower:]')"
  if [ "${ACTUAL}" != "${EXPECTED}" ]; then
    echo "error: SHA256 checksum mismatch for ${ASSET} (expected ${EXPECTED}, got ${ACTUAL})" >&2
    exit 1
  fi
  echo "Checksum verified."
fi

chmod 0755 "${TMP_BIN}"
mkdir -p "${INSTALL_DIR}"
STAGE_TARGET="${INSTALL_DIR}/.agcli.tmp.$$"
cp "${TMP_BIN}" "${STAGE_TARGET}"
chmod 0755 "${STAGE_TARGET}"
mv -f "${STAGE_TARGET}" "${INSTALL_DIR}/agcli"

echo "Installed agcli to ${INSTALL_DIR}/agcli"
if "${INSTALL_DIR}/agcli" version 2>/dev/null; then
  :
fi

case ":${PATH}:" in
  *":${INSTALL_DIR}:"*) ;;
  *)
    echo "note: ${INSTALL_DIR} is not in your PATH. Add it with:" >&2
    echo "  export PATH=\"${INSTALL_DIR}:\$PATH\"" >&2
    ;;
esac
