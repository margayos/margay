#!/usr/bin/env bash
# Run a script as root on a disk image, without root here: a throwaway machine starts from the ISO and does it.
#   tools/vm-root.sh <script> <image under out/> [files the script needs...]      ISO=file under out/ (standard: the newest)
#   KEEP=1: only to look, nothing on the image changes
# Inside, the image is /dev/nvme0n1, and the script runs in a folder with the other files. Prints what the script says, ends with its result.
set -euo pipefail
B="$(cd "$(dirname "$0")/../.." && pwd)"; job=$1 img=$2; shift 2
iso="$B/out/${ISO:-$(cd "$B/out" && ls -t margayos-*.iso tested/margayos-*.iso 2> /dev/null | head -1 || true)}"; [[ -f $iso ]] || { echo "No ISO in out/"; exit 1; }
V=$(mktemp -d "$B/out/vm-root.XXXX"); trap 'chmod -R u+w "$V"; rm -rf "$V"' EXIT; mkdir "$V/job"; cp "$job" "$V/job/job"; (($# == 0)) || cp "$@" "$V/job/"
printf '#!/bin/bash\nexec > /dev/ttyS1 2>&1; cd /run/job; export L=/dev/nvme0n1; udevadm settle; bash ./job; echo "RESULT $?"; sync\n' > "$V/job/go"
tar -cf "$V/job.tar" -C "$V/job" .; k=arch/boot/x86_64; bsdtar -xf "$iso" -C "$V" $k/vmlinuz-linux-hardened $k/initramfs-linux-hardened.img boot/grub/grub.cfg
timeout "${LIMIT:-300}" "$B/margayos/tools/qemu.sh" -name root -machine q35 -accel kvm -cpu host -smp 4 -m 2048 -display none -nic none -monitor none \
    -serial "file:$V/start.log" -serial "file:$V/said.log" -no-reboot -kernel "$V/$k/vmlinuz-linux-hardened" -initrd "$V/$k/initramfs-linux-hardened.img" \
    -append "archisobasedir=arch $(grep -o 'archisosearchuuid=[^ ]*' "$V/boot/grub/grub.cfg" | head -1) copytoram=n console=ttyS0 quiet systemd.unit=kernel-command-line.target \
systemd.run=\"/usr/bin/bash -c 'mkdir /run/job; tar -xf /dev/disk/by-id/virtio-job -C /run/job; bash /run/job/go'\" systemd.run_success_action=poweroff-force systemd.run_failure_action=poweroff-force" \
    -drive "if=none,id=iso,format=raw,readonly=on,file=$iso" -device virtio-blk-pci,drive=iso \
    -drive "if=none,id=job,format=raw,readonly=on,file=$V/job.tar" -device virtio-blk-pci,drive=job,serial=job \
    -drive "if=none,id=hd,format=raw,discard=unmap,detect-zeroes=unmap,cache=unsafe${KEEP:+,snapshot=on},file=$B/out/$img" -device nvme,serial=image,drive=hd || true
[[ ! -s $V/said.log ]] || tr -d '\r' < "$V/said.log" | grep -v '^RESULT '
r=$(tr -d '\r' < "$V/said.log" 2> /dev/null | sed -n 's/^RESULT //p'); [[ $r ]] || { echo "The machine did not finish:"; tail -5 "$V/start.log" 2> /dev/null; exit 1; }; exit "$r"
