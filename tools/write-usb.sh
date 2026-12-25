#!/usr/bin/env bash
# Write the ISO to a USB stick, then read the stick back and compare. Erases the stick.
#   tools/write-usb.sh [file.iso]      (standard: the newest one in ../out)
# It offers USB drives only, never the computer's own disks or a drive the running system uses.
set -euo pipefail
here=$(dirname "$(readlink -f "$0")")
iso=${1:-$(ls -t "$here"/../../out/margayos-*.iso 2>/dev/null | head -1 || true)}
[[ -f $iso ]] || { echo "Usage: write-usb.sh FILE.iso"; exit 1; }
iso=$(readlink -f "$iso"); size=$(stat -c %s "$iso")
gb() { numfmt --to=si --format=%.1f "$1" | sed -E 's/^ +//; s/([A-Z])$/ \1B/; t; s/$/ B/'; }
echo "Image: ${iso##*/}, $(gb "$size")"
sum=$(cat "${iso%/*}/SHA256SUMS" "$iso.sha256" 2>/dev/null | grep -F " ${iso##*/}" | head -1 || true)
if [[ $sum ]]; then
    printf 'Checking the image... '
    [[ $(sha256sum < "$iso" | cut -c1-64) == "${sum:0:64}" ]] && echo "good" || { echo "damaged. Copy or download it again."; exit 1; }
fi

sticks=()
while read -r d; do
    lsblk -nro MOUNTPOINTS "$d" | grep -qE '^(/|/home|/usr|/var|/boot.*|/run/archiso.*|\[SWAP\])$' || sticks+=("$d")
done < <(lsblk -bdnpo NAME,TRAN,TYPE,RO,SIZE | awk -v need="$size" '$2 == "usb" && $3 == "disk" && !$4 && $5 >= need { print $1 }')
((${#sticks[@]})) || { echo "No USB stick of $(gb "$size") or more found. Plug one in and start this again."; exit 1; }

echo; echo "USB drives:"
for i in "${!sticks[@]}"; do
    d=${sticks[i]}; bytes=$(lsblk -bdno SIZE "$d")
    echo "  $((i + 1))) $(lsblk -dno VENDOR,MODEL "$d" | tr -s ' '), $(gb "$bytes")  ($d)"
    ((bytes < 300 * 10 ** 9)) || echo "     That is large for a stick. Is it your backup drive?"
    parts=$(lsblk -nrpo NAME "$d" | sed 1d)
    for p in ${parts:-$d}; do
        one() { lsblk -dno "$1" "$p" | sed 's/^ *//; s/ *$//'; }
        label=$(one LABEL); used=$(one FSUSED)
        if [[ $label$(one FSTYPE) ]]; then echo "     holds ${label:-something without a name}, $(one SIZE)${used:+, $used used}"
        else echo "     no readable files found, $(one SIZE)"; fi
    done
done
echo; read -rp "Which one becomes the MargayOS stick? (number, or Enter to stop) " n
[[ $n =~ ^[0-9]+$ ]] && ((n >= 1 && n <= ${#sticks[@]})) || { echo "Stopped. Nothing was changed."; exit 1; }
d=${sticks[n - 1]}
read -rp "Everything on $(lsblk -dno VENDOR,MODEL "$d" | tr -s ' ') is erased for good. Type YES to go on: " sure
[[ $sure == YES ]] || { echo "Stopped. Nothing was changed."; exit 1; }

sudo -v
lsblk -nrpo NAME,MOUNTPOINTS "$d" | while read -r p m; do [[ -z $m ]] || udisksctl unmount -b "$p" > /dev/null 2>&1 || sudo umount "$p"; done
echo "Writing..."
sudo dd if="$iso" of="$d" bs=4M oflag=direct conv=fsync status=progress
echo "Reading it back to check it..."
sudo blockdev --flushbufs "$d"
if sudo dd if="$d" bs=4M iflag=direct,count_bytes count="$size" status=progress | cmp -s - "$iso"; then
    sync; udisksctl power-off -b "$d" > /dev/null 2>&1 || true
    echo; echo "Done: the stick is a perfect copy. You can pull it out."
else
    echo; echo "The stick does not hold what was written: it is worn out or not what it claims to be. Use another one."; exit 1
fi
