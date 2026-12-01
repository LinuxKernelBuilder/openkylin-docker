#!/usr/bin/env bash
set -euo pipefail
target=${1:?base, dev or kernel}
image=${2:?image reference}
arch=${3:?expected dpkg architecture}
test "$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image")" = "linux/$arch"
docker run --rm "$image" sh -ec '
    . /etc/os-release
    test "$ID/$VERSION_ID/$VERSION_CODENAME" = openkylin/2.0/nile
    test "$PRETTY_NAME" = "openKylin 2.0 SP2"
    test "$(dpkg --print-architecture)" = "$1"
    findings=$(dpkg --audit)
    test -z "$findings"
    dpkg-query -W apt bash ca-certificates openkylin-keyring
    test -s /etc/ssl/certs/ca-certificates.crt
    grep -Fq "signed-by=/etc/apt/keyrings/openkylin.gpg" /etc/apt/sources.list
' sh "$arch"
docker run --rm --user 0 "$image" apt-get -o APT::Update::Error-Mode=any update
if [[ $target != base ]]; then
    docker run --rm "$image" sh -ec '
        test "$(id -u)" = 1000
        cd "$(mktemp -d)"
        echo "int main(void){return 0;}" > hello.c
        ccache gcc -c hello.c
        gcc hello.o -o hello
        ./hello
        clang -fuse-ld=lld hello.c -o hello
        ./hello
        echo "fn main() {}" > hello.rs
        rustc hello.rs -o hello
        ./hello
    '
fi
if [[ $target == kernel ]]; then
    docker run --rm "$image" sh -ec 'make --version && dpkg-buildpackage --version && pahole --version && bison --version && flex --version'
fi
