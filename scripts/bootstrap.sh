#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
arch=$(dpkg --print-architecture)
case "$arch" in amd64|arm64) ;; *) echo "Unsupported native architecture: $arch" >&2; exit 1;; esac
./scripts/archive.sh
tmp=$(mktemp -d /tmp/openkylin-bootstrap.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
chmod 0755 "$tmp"
install -m 0644 .build/archive/archive.gpg "$tmp/keyring.gpg"
sed "s|/etc/apt/keyrings/openkylin.gpg|$tmp/keyring.gpg|" .build/archive/sources.list > "$tmp/sources.list"
mapfile -t sources < "$tmp/sources.list"
sudo mmdebstrap --mode=root --variant=essential --architectures="$arch" \
    --hook-dir=/usr/share/mmdebstrap/hooks/merged-usr \
    --aptopt='Acquire::Retries "3"' \
    --setup-hook="mkdir -p \"\$1$tmp\"" \
    --setup-hook="upload $tmp/keyring.gpg $tmp/keyring.gpg" \
    --customize-hook="rm -r \"\$1$tmp\"" \
    --include=apt,ca-certificates,passwd,bash \
    --customize-hook="mkdir -p \"\$1/etc/apt/keyrings\"" \
    --customize-hook='upload .build/archive/archive.gpg /etc/apt/keyrings/openkylin.gpg' \
    --customize-hook='upload .build/archive/sources.list /etc/apt/sources.list' \
    nile "$tmp/rootfs.tar.gz" "${sources[@]}"
mv "$tmp/rootfs.tar.gz" .build/rootfs.tar.gz
