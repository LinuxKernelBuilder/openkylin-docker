#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
arch=$(dpkg --print-architecture)
case "$arch" in amd64|arm64) ;; *) echo "Unsupported native architecture: $arch" >&2; exit 1;; esac
./scripts/archive.sh
archive=https://mirrors.dotsrc.org/openkylin
key=/etc/apt/keyrings/openkylin.gpg
sources=.build/archive/sources.list
for suite in huanghe huanghe-updates huanghe-security; do
    echo "deb [signed-by=$key] $archive $suite main"
done > "$sources"
tmp=$(mktemp -d /tmp/openkylin-bootstrap.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
chmod 0755 "$tmp"
install -m 0644 .build/archive/archive.gpg "$tmp/keyring.gpg"
deb="deb [signed-by=$tmp/keyring.gpg] $archive"
sudo mmdebstrap --mode=root --variant=essential --architectures="$arch" \
    --hook-dir=/usr/share/mmdebstrap/hooks/merged-usr \
    --aptopt='Acquire::Retries "3"' \
    --setup-hook="mkdir -p \"\$1$tmp\"" \
    --setup-hook="upload $tmp/keyring.gpg $tmp/keyring.gpg" \
    --customize-hook="rm -r \"\$1$tmp\"" \
    --include=apt,ca-certificates,passwd,bash \
    --customize-hook="mkdir -p \"\$1/etc/apt/keyrings\"" \
    --customize-hook="upload .build/archive/archive.gpg $key" \
    --customize-hook='upload .build/archive/sources.list /etc/apt/sources.list' \
    huanghe "$tmp/rootfs.tar.gz" \
    "$deb huanghe main" "$deb huanghe-updates main" "$deb huanghe-security main"
mv "$tmp/rootfs.tar.gz" .build/rootfs.tar.gz
