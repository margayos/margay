#!/usr/bin/env bash
# Run a command inside the Arch build chroot, serialized with a lock so
# concurrent callers never stack /proc,/sys,/dev mounts.
#   usage: tools/chroot-run.sh <sudo-password-file> <command...>
# Inside: /margay = this repo, /work = compressed scratch disk, /out = finished ISOs
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_ROOT="$(dirname "$REPO")"
R="$BUILD_ROOT/root.x86_64"
PW="$(realpath "$1")"; shift
s() { sudo -S -p '' "$@" < "$PW"; }

exec 9>"$BUILD_ROOT/.chroot.lock"
flock 9

# root must be a mountpoint for arch-chroot/pacman's CheckSpace
mountpoint -q "$R" || s mount --bind "$R" "$R"
# clear stale nested mounts from interrupted sessions (deepest first)
awk -v r="$R/" 'index($2, r) == 1 {print $2}' /proc/self/mounts | sort -r | while read -r m; do
    s umount -l "$m" 2>/dev/null || true
done

mkdir -p "$BUILD_ROOT/out"
IMG="$R/var/lib/margay-work.img"
if [[ ! -f $IMG ]]; then
    # sparse scratch file; compression and a single copy of the metadata keep the peak near 5 GB
    s "$R/usr/bin/arch-chroot" "$R" sh -c 'pacman -Sy --noconfirm --needed btrfs-progs >/dev/null &&
        truncate -s 40G /var/lib/margay-work.img && mkfs.btrfs -q -m single -L margay-work /var/lib/margay-work.img'
fi
s mkdir -p "$R/margay" "$R/work" "$R/out"
s mount --bind "$REPO" "$R/margay"
s mount --bind "$BUILD_ROOT/out" "$R/out"
s mount -o loop,compress-force=zstd:5,noatime,discard=sync "$IMG" "$R/work"
s "$R/usr/bin/arch-chroot" "$R" "$@"
