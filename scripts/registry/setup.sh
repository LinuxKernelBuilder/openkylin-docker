#!/usr/bin/env bash
set -euo pipefail
case "$(dpkg --print-architecture)" in
    amd64) arch=amd64; sum=3737fbbdd791e04e7a831640b681f3397a376498e80e2ad9b1b2d27296f239bc ;;
    arm64) arch=arm64; sum=9f349bab5c407ac04f3dabf99c7c7a6b0f9e9723c23f2775380e804d02c6dbb9 ;;
    *) exit 2 ;;
esac
bin=$(mktemp -d "${RUNNER_TEMP:?}/registry-cli.XXXXXX")
curl -fsSL --retry 3 --proto '=https' --proto-redir '=https' \
    "https://github.com/regclient/regclient/releases/download/v0.11.7/regctl-linux-$arch" -o "$bin/regctl"
echo "$sum  $bin/regctl" | sha256sum -c -
chmod +x "$bin/regctl"
echo "$bin" >> "${GITHUB_PATH:?}"
