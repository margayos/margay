#!/bin/bash
# Runs INSIDE the Arch chroot as root: fonts for the boot menu and the unlock screen, from JetBrains Mono.
set -euo pipefail
pacman -Q ttf-jetbrains-mono >/dev/null 2>&1 || pacman -Sy --noconfirm --needed ttf-jetbrains-mono >/dev/null
T=/margay/packages/margay-system/root/usr/share/grub/themes/margay F=$(dirname "$(pacman -Qlq ttf-jetbrains-mono | grep -m1 'Mono-Regular.ttf')")
for s in 16 20; do grub-mkfont -s $s -r 0x20-0x17F,0x2010-0x2026,0x2190-0x2193,0x2500-0x2593 -o "$T/mono-$s.pf2" "$F/JetBrainsMono-Regular.ttf"; done
grub-mkfont -s 30 -r 0x20-0x7E -o "$T/title-30.pf2" "$F/JetBrainsMono-Bold.ttf"
chmod 644 "$T"/*.pf2; for f in "$T"/*.pf2; do strings "$f" | sed -n '1,8p' | grep -a JetBrains; done; ls -l "$T"
