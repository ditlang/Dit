#!/bin/sh
# tools/release-tarball.sh — Package Dit v0.13.0-alpha release tarball + SHA-256 checksum (POSIX sh).
set -eu

VERSION="0.13.0-alpha"
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OS=$(uname -s | tr '[:upper:]' '[:lower:]')
ARCH=$(uname -m)
PKG="dit-${VERSION}-${OS}-${ARCH}"
OUT="/tmp/${PKG}.tar.gz"
SUM="${OUT}.sha256"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
STAGE="${TMP}/${PKG}"

# Verify required inputs exist before staging.
for p in \
    build/dit \
    build/dit-watch \
    dit \
    dit.ps1 \
    compiler/ditc.ll \
    compiler/dit_nostd.ll \
    compiler/targets \
    std \
    tools \
    docs/ABI_STABILITY.md
do
    if [ ! -e "${ROOT}/${p}" ]; then
        echo "error: missing required path: ${p}" >&2
        exit 1
    fi
done

mkdir -p "${STAGE}/build" "${STAGE}/compiler" "${STAGE}/docs"

cp -p "${ROOT}/build/dit" "${STAGE}/build/dit"
cp -p "${ROOT}/build/dit-watch" "${STAGE}/build/dit-watch"
cp -p "${ROOT}/dit" "${STAGE}/dit"
cp -p "${ROOT}/dit.ps1" "${STAGE}/dit.ps1"
cp -p "${ROOT}/compiler/ditc.ll" "${STAGE}/compiler/ditc.ll"
cp -p "${ROOT}/compiler/dit_nostd.ll" "${STAGE}/compiler/dit_nostd.ll"
cp -Rp "${ROOT}/compiler/targets" "${STAGE}/compiler/targets"
cp -Rp "${ROOT}/std" "${STAGE}/std"
cp -Rp "${ROOT}/tools" "${STAGE}/tools"
rm -rf "${STAGE}/tools/__pycache__"
cp -p "${ROOT}/docs/ABI_STABILITY.md" "${STAGE}/docs/ABI_STABILITY.md"

tar -czf "${OUT}" -C "${TMP}" "${PKG}"

# Verify archive integrity and listing.
tar -tzf "${OUT}" >/dev/null

# Write SHA-256 checksum file.
if command -v shasum >/dev/null 2>&1; then
    (cd /tmp && shasum -a 256 "${PKG}.tar.gz") > "${SUM}"
elif command -v sha256sum >/dev/null 2>&1; then
    (cd /tmp && sha256sum "${PKG}.tar.gz") > "${SUM}"
else
    echo "error: neither shasum nor sha256sum found" >&2
    exit 1
fi

SIZE=$(wc -c < "${OUT}" | tr -d ' ')
echo "tarball:  ${OUT}"
echo "size:     ${SIZE} bytes"
echo "checksum: $(cat "${SUM}")"
echo "verify:   tar -tzf OK ($(tar -tzf "${OUT}" | wc -l | tr -d ' ') entries)"
