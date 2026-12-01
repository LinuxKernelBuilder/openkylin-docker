#!/usr/bin/env bash
# Runs inside the openKylin compiler image as the builder user.
set -euo pipefail
trap 'echo "Kernel packaging failed at line $LINENO: $BASH_COMMAND" >&2' ERR
arch=$(dpkg --print-architecture)
version=${1:?kernel version}
case "$arch" in amd64) karch=x86_64 ;; arm64) karch=arm64 ;; *) exit 2 ;; esac
cd /work
tar -xf "/inputs/linux-$version.tar.xz"
cd "linux-$version"
cat /inputs/common.config "/inputs/$arch.config" > /work/minimal.config
make ARCH="$karch" KCONFIG_ALLCONFIG=/work/minimal.config alldefconfig
release=$(make -s ARCH="$karch" kernelrelease)
[[ $release == "$version-$arch-xxtxtop-minimal" ]]
export DEBFULLNAME='openKylin image CI' DEBEMAIL='ci@example.invalid'
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=openkylin
make -j"$(nproc)" ARCH="$karch" KDEB_PKGVERSION="$version-1" KDEB_COMPRESS=gzip bindeb-pkg
mkdir -p /work/results /work/packages /work/headers /work/module
cp .config /work/results/kernel.config
printf '%s\n' "$release" > /work/results/release
cd /work
for kind in image headers; do
    pkg="linux-$kind-${release}_$version-1_$arch.deb"
    test "$(dpkg-deb -f "$pkg" Architecture)" = "$arch"
    test "$(dpkg-deb -f "$pkg" Package)" = "linux-$kind-$release"
    mv "$pkg" packages/
done
(cd packages && sha256sum ./*.deb) > results/packages.sha256
dpkg-deb -x packages/linux-headers-*.deb headers
cp /tests/probe.c module/
echo 'obj-m := probe.o' > module/Makefile
make -C "headers/usr/src/linux-headers-$release" M="$PWD/module" modules
readelf -p .modinfo module/probe.ko | tee results/module-info.txt
grep -F "vermagic=$release " results/module-info.txt
