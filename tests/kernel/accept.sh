#!/usr/bin/env bash
# Linux host: extract the kernel from its installable package and boot it in QEMU.
set -euo pipefail
trap 'echo "Kernel acceptance failed at line $LINENO: $BASH_COMMAND" >&2' ERR
image=${1:?kernel image}
arch=$(dpkg --print-architecture)
case "$arch" in
    amd64) qemu=(qemu-system-x86_64 -machine q35 -cpu max); serial=ttyS0; machine=x86_64 ;;
    arm64) qemu=(qemu-system-aarch64 -machine virt -cpu cortex-a72); serial=ttyAMA0; machine=aarch64 ;;
    *) exit 2 ;;
esac
tests=$(cd "$(dirname "$0")" && pwd)
inputs=$(mktemp -d)
workspace=$(mktemp -d)
trap 'rm -rf "$inputs"; sudo rm -rf "$workspace"' EXIT
chmod 0755 "$inputs" "$workspace"
sudo chown 1000:1000 "$workspace"
version=7.3.7
consumer=bea8c7761fe0a4ece5d2c3d812c5a75cc11a3f63
url="https://raw.githubusercontent.com/XXTX-TOP/Linux-kernel_deb_builder/$consumer/configs/minimal"
fetch() { curl --proto '=https' --proto-redir '=https' --retry 3 -fsSL "$1" -o "$inputs/$2"; }
fetch "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$version.tar.xz" "linux-$version.tar.xz"
fetch "$url/common.config" common.config
fetch "$url/$arch.config" "$arch.config"
(cd "$inputs" && sha256sum --check --ignore-missing "$tests/inputs.sha256" && test -s "$arch.config" && test -s common.config)
result_dir="$PWD/.build/kernel-evidence"
mkdir -p "$result_dir"
build_status=0
docker run --rm --network none -v "$workspace:/work" -v "$inputs:/inputs:ro" -v "$tests:/tests:ro" "$image" /tests/package.sh "$version" || build_status=$?
if [[ -d $workspace/results ]]; then cp "$workspace/results/"* "$result_dir/"; fi
if (( build_status != 0 )); then exit "$build_status"; fi
release=$(cat "$workspace/results/release")
echo "Installing image and headers for $release in a fresh container"
docker run --rm --network none --user 0 -v "$workspace/packages:/packages:ro" "$image" sh -exc '
    dpkg -i /packages/*.deb
    test -s "/boot/vmlinuz-$1"
    test -f "/lib/modules/$1/build/Makefile"
    test -z "$(dpkg --audit)"
' sh "$release"

dpkg-deb --fsys-tarfile "$workspace"/packages/linux-image-*.deb | tar -xOf - "./boot/vmlinuz-$release" > "$inputs/kernel"
if [[ $arch == arm64 ]] && gzip -t "$inputs/kernel" 2>/dev/null; then
    mv "$inputs/kernel" "$inputs/kernel.gz"
    gzip -d "$inputs/kernel.gz"
fi

cat > "$inputs/files" <<LIST
dir /bin 0755 0 0
dir /dev 0755 0 0
dir /sys 0755 0 0
nod /dev/console 0600 0 0 c 5 1
file /init $tests/guest-init 0755 0 0
file /bin/busybox /bin/busybox 0755 0 0
file /probe.ko $workspace/module/probe.ko 0644 0 0
LIST
"$workspace/linux-$version/usr/gen_init_cpio" "$inputs/files" | gzip -n > "$inputs/initramfs.gz"
log="$result_dir/boot.log"
timeout --kill-after=5s 240s "${qemu[@]}" -accel tcg -smp 2 -m 1024 -nographic -no-reboot -nic none \
    -kernel "$inputs/kernel" -initrd "$inputs/initramfs.gz" -append "console=$serial rdinit=/init panic=-1" > "$log" 2>&1 || { tail -60 "$log"; exit 1; }
tr -d '\r' < "$log" | grep -Fx "OPENKYLIN_BOOT_OK $release $machine module=probe"
