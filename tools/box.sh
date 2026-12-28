#!/usr/bin/env bash
# Run a command as root of the build box: a small Arch Linux in ../root.x86_64, started with rootless podman. That needs no sudo, and the box
# sees nothing of this computer but the folders below.
#   usage: tools/box.sh <command...>          KEY=1 tools/box.sh ...: with the key that signs the ISO
# Inside: /margay = a copy of what is committed here, /work = scratch space, /out = finished ISOs
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; B="$(dirname "$REPO")"; R="$B/root.x86_64"; W="$B/work"
exec 9> "$B/.box.lock"; flock 9 # one at a time
mkdir -p "$B/out" "$W"
if [[ ! -e $R/usr/bin/pacman ]]; then
    podman rm -f margay-seed > /dev/null 2>&1 || true; podman create -q --name margay-seed docker.io/archlinux/archlinux:base-devel true > /dev/null
    mkdir -p "$R"; podman export margay-seed | podman unshare tar -xp --xattrs --xattrs-include='*' -C "$R"; podman rm margay-seed > /dev/null
fi
[[ ! -s /etc/pacman.d/mirrorlist ]] || podman unshare cp /etc/pacman.d/mirrorlist "$R/etc/pacman.d/mirrorlist" # an Arch computer knows the fast ones
podman unshare rm -rf "$W/margay"; mkdir "$W/margay"; git -C "$REPO" archive HEAD | tar -x -C "$W/margay"
keys=(); [[ -z ${KEY:-} ]] || for f in key crt cer; do keys+=(-v "$REPO/keys/iso.$f:/margay/keys/iso.$f:ro"); done
exec podman run --rm -i --hostname box --cap-add SYS_ADMIN --security-opt unmask=ALL -v "$W/margay:/margay" -v "$W:/work" -v "$B/out:/out" "${keys[@]}" \
    -e MARGAY_ZSTD -e KEEP_ROOTFS --workdir / --rootfs "$R" "$@"
