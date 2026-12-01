#!/usr/bin/env bash
# Run from the repository root. The signed metadata also identifies cache inputs.
set -euo pipefail
archive=https://mirrors.dotsrc.org/openkylin
state=.build/archive
mkdir -p "$state"
download() {
    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
        --connect-timeout 15 --max-time 120 --retry 3 "$1" -o "$2"
}
keyring=$state/archive.gpg
# The upstream repository and archive contain the same pinned keyring.
commit=ba475dba31370b7731e0b0c0dfd7c68d3fac531e
if ! download "https://raw.githubusercontent.com/openkylin/openkylin-keyring/$commit/keyrings/openkylin-archive-keyring.gpg" "$keyring"; then
    download "https://archive.openkylin.top/openkylin/pool/main/o/openkylin-keyring/openkylin-keyring_2022.05.12-ok3.tar.xz" "$state/keyring.tar.xz"
    echo "023b1af9e2ba8a56b9b6c939d7a12728e2644090f2de1966c98bfe262d96c0b9  $state/keyring.tar.xz" | sha256sum -c -
    tar -xOf "$state/keyring.tar.xz" openkylin-keyring-ok3/keyrings/openkylin-archive-keyring.gpg > "$keyring"
fi
echo "5743a461eaad03a40caddfb115d8dc77663e6565c2161c470dc5a94ea98df1f2  $keyring" | sha256sum -c -
sources="$state/sources.list"
: > "$sources"
for suite in nile nile-updates nile-security nile.bedrock nile.bedrock-updates nile.bedrock-security; do
    codename=${suite%%-*}
    version=2.0
    if [[ $codename == nile.bedrock ]]; then version=2.0sp2; fi
    download "$archive/dists/$suite/InRelease" "$state/$suite.InRelease"
    gpgv --keyring "$PWD/$keyring" --output - "$state/$suite.InRelease" > "$state/$suite.Release"
    grep -Fxq 'Origin: openKylin' "$state/$suite.Release"
    grep -Fxq "Suite: $suite" "$state/$suite.Release"
    grep -Fxq "Codename: $codename" "$state/$suite.Release"
    grep -Fxq "Version: $version" "$state/$suite.Release"
    echo "deb [signed-by=/etc/apt/keyrings/openkylin.gpg] $archive $suite main" >> "$sources"
done
