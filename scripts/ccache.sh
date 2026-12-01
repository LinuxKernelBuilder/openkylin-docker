#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "$(dpkg --print-architecture)" in
    amd64) cpu=x86_64; sum=9ac91421d7372565118cb421e4dc2d03f273a11ab81ab9e051fd1cb4577222d7 ;;
    arm64) cpu=aarch64; sum=5af4c73f9a2c2ed27c17e48cf06868202738fecf8036cfbcdd7eb679930670cb ;;
    *) exit 1 ;;
esac
dir=ccache-4.14.3-linux-$cpu-glibc
mkdir -p .build
tmp=$(mktemp -d .build/ccache.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 \
    "https://github.com/ccache/ccache/releases/download/v4.14.3/$dir.tar.gz" -o "$tmp/ccache.tar.gz"
echo "$sum  $tmp/ccache.tar.gz" | sha256sum -c -
tar -xOf "$tmp/ccache.tar.gz" "$dir/ccache" > "$tmp/ccache"
tar -xOf "$tmp/ccache.tar.gz" "$dir/LICENSE.md" > .build/ccache-LICENSE.md
install -m 0755 "$tmp/ccache" .build/ccache
