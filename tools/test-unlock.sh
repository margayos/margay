#!/bin/bash
# A small disk to look at our unlock screen without a whole installation: MBR, EFI partition, LUKS2+Btrfs with a tiny boot menu.
#   tools/test-unlock.sh [SCREEN], then CARD=VGA,vgamem_mb=64 SIZE=SCREEN tools/vm.sh unl --disk unl.img --fw bios (or uefi). The password is:  margay test"1$
#   OUT=other.img: another name for the disk. SCREEN, standard 1280x800: the picture is fitted to this size
set -euo pipefail
if [[ -z ${L:-} ]]; then # here on the computer: the work that needs root happens in a throwaway machine, which runs this file again
    cd "$(dirname "$0")/.."; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; I=${OUT:-unl.img}; rm -f "../out/$I"; truncate -s 500M "../out/$I"
    mkdir -p "$T/drm/card1-eDP-1"; echo connected > "$T/drm/card1-eDP-1/status"; echo "${1:-1280x800}" > "$T/drm/card1-eDP-1/modes"
    tar --owner=0 --group=0 -cf "$T/root.tar" -C "$T" drm -C "$PWD/packages/margay-system/root" etc/grub.d usr/share/grub/themes usr/local/bin/margay-secureboot
    tools/vm-root.sh tools/test-unlock.sh "$I" "$T/root.tar"; exit
fi
set -x
rm -rf /usr/share/grub/themes/margay; tar -xf root.tar -C /; chmod 755 /etc/grub.d/30_margay_other_systems
grep -q "^GRUB_ENABLE_CRYPTODISK=y" /etc/default/grub || echo "GRUB_ENABLE_CRYPTODISK=y" >> /etc/default/grub
printf 'label: dos\nstart=2048,size=131072,type=ef\ntype=83\n' | sfdisk -q "$L"; udevadm settle; sleep 1
mkfs.fat -F32 "${L}p1" >/dev/null; echo -n 'margay test"1$' | cryptsetup luksFormat -q --type luks2 --pbkdf argon2id --pbkdf-memory 65536 --iter-time 500 "${L}p2" -
echo -n 'margay test"1$' | cryptsetup open "${L}p2" unl -
mkfs.btrfs -q /dev/mapper/unl; mkdir -p /mnt/t; mount -t btrfs /dev/mapper/unl /mnt/t; btrfs subvolume create /mnt/t/@; umount /mnt/t; mount -t btrfs -o subvol=@ /dev/mapper/unl /mnt/t
mkdir -p /mnt/t/boot/grub /mnt/t/boot/efi; mount -t vfat "${L}p1" /mnt/t/boot/efi
echo "menuentry 'IT WORKS: real boot menu' { echo hi; sleep 5; }" > /mnt/t/boot/grub/grub.cfg
# the test firmware starts small and does not know the screen's own size: ask for it
sed -e 's/^case "${1:-}" in/[[ ${T:-} ]] \&\& return 0\n&/' -e "s/gfxmode=auto/gfxmode=$(</drm/card1-eDP-1/modes),auto/" /usr/local/bin/margay-secureboot > /tmp/sb.sh
unshare -m bash -euxc 'mount --bind /mnt/t/boot /boot; mount --bind /mnt/t/boot/efi /boot/efi; mount --bind /drm /sys/class/drm; T=1; . /tmp/sb.sh; time looks; file /boot/grub/themes/margay/background.jpg; ls -l /boot/grub/themes/margay; sbat_csv /tmp/s.csv; mkdir -p /boot/efi/EFI/BOOT; start_image efi /boot/efi/EFI/BOOT/BOOTX64.EFI /tmp/s.csv; ls -l /boot/efi/EFI/BOOT; bios $L; ls -l /boot/grub/i386-pc/*.img; df -h /boot/efi'
umount -R /mnt/t; cryptsetup close unl
