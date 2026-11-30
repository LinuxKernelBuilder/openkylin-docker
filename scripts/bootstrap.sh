#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
arch=$(dpkg --print-architecture)
case "$arch" in amd64|arm64) ;; *) echo "Unsupported native architecture: $arch" >&2; exit 1;; esac
./scripts/archive.sh
archive=https://archive.openkylin.top/openkylin
key=/etc/apt/keyrings/openkylin.gpg
sources=.build/archive/sources.list
for suite in huanghe huanghe-updates huanghe-security; do
    echo "deb [signed-by=$key] $archive $suite main"
done > "$sources"
tmp=$(mktemp -d .build/bootstrap.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
sudo mmdebstrap --mode=root --variant=essential --architectures="$arch" \
    --keyring="$PWD/.build/archive/archive.gpg" --aptopt='Acquire::Retries "3"' \
    --include=apt,ca-certificates,passwd,bash \
    --customize-hook="mkdir -p \"\$1/etc/apt/keyrings\"" \
    --customize-hook='copy-in .build/archive/archive.gpg /etc/apt/keyrings/' \
    --customize-hook="mv \"\$1/etc/apt/keyrings/archive.gpg\" \"\$1$key\"" \
    --customize-hook='upload .build/archive/sources.list /etc/apt/sources.list' \
    huanghe "$tmp/rootfs.tar.gz" \
    "deb $archive huanghe main" "deb $archive huanghe-updates main" "deb $archive huanghe-security main"
mv "$tmp/rootfs.tar.gz" .build/rootfs.tar.gz
