#!/bin/bash
# Inside the chroot: verify every package resolves, print download/installed size.
# One resolve for the whole list: pacman names every missing target in a single pass.
D=$(mktemp -d); mkdir "$D/db"; trap 'rm -rf "$D"' EXIT
O="--config /margay/archiso/pacman.conf --dbpath $D/db"
for i in 1 2 3; do timeout 40 pacman -Sy $O >/dev/null 2>"$D/e" && break; cat "$D/e"; sleep 2; done
mapfile -t L < <(grep -vE '^\s*(#|$)' /margay/archiso/packages.x86_64)
if ! pacman -Sp $O --noconfirm --print-format '%n %s' "${L[@]}" > "$D/all" 2>"$D/e"; then cat "$D/e"; exit 1; fi
awk '{n++; s+=$2} END {printf "%d packages, %.2f GiB download\n", n, s/2^30}' "$D/all"
cut -d' ' -f1 "$D/all" | xargs pacman -Si $O 2>/dev/null | awk -F': ' -v f="$D/sizes" '/^Name/{n=$2} /^Installed Size/{split($2,a," "); m=a[2]=="GiB"?1024:a[2]=="KiB"?1/1024:1; v=a[1]*m; t+=v; print v, n > f} END{printf "%.2f GiB installed\n", t/1024}'
sort -rn "$D/sizes" | head -45 | awk '{printf "%s:%d ", $2, $1}'; echo
