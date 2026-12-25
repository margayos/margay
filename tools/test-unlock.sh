#!/bin/bash
# test image: MBR, EFI partition, LUKS2+Btrfs with a tiny boot menu; our unlock screen for UEFI and BIOS
set -euxo pipefail
grep -q "^GRUB_ENABLE_CRYPTODISK=y" /etc/default/grub || echo "GRUB_ENABLE_CRYPTODISK=y" >> /etc/default/grub
I=/out/vm/unl.img; rm -f $I; truncate -s 500M $I
printf 'label: dos\nstart=2048,size=131072,type=ef\ntype=83\n' | sfdisk -q $I
L=$(losetup -fP --show $I); trap 'umount -R /mnt/t || true; cryptsetup close unl || true; losetup -d $L' EXIT
sleep 1; mkfs.fat -F32 ${L}p1 >/dev/null; echo -n 'margay test"1$' | cryptsetup luksFormat -q --type luks2 --pbkdf argon2id --pbkdf-memory 65536 --iter-time 500 ${L}p2 -
echo -n 'margay test"1$' | cryptsetup open ${L}p2 unl -
mkfs.btrfs -q /dev/mapper/unl; mkdir -p /mnt/t; mount /dev/mapper/unl /mnt/t; btrfs subvolume create /mnt/t/@; umount /mnt/t; mount -o subvol=@ /dev/mapper/unl /mnt/t
mkdir -p /mnt/t/boot/grub /mnt/t/boot/efi; mount ${L}p1 /mnt/t/boot/efi
echo "menuentry 'IT WORKS: real boot menu' { echo hi; sleep 5; }" > /mnt/t/boot/grub/grub.cfg
mkdir -p /usr/share/grub/themes; rm -rf /usr/share/grub/themes/margay; cp -r /margay/packages/margay-system/root/usr/share/grub/themes/margay /usr/share/grub/themes/
cp /margay/packages/margay-system/root/etc/grub.d/30_margay_other_systems /etc/grub.d/; chmod 755 /etc/grub.d/30_margay_other_systems
sed 's/^case "${1:-}" in/[[ ${T:-} ]] \&\& return 0\n&/' /margay/packages/margay-system/root/usr/local/bin/margay-secureboot > /tmp/sb.sh
export L; unshare -m bash -euxc 'mount --bind /mnt/t/boot /boot; mount --bind /mnt/t/boot/efi /boot/efi; T=1; . /tmp/sb.sh; sbat_csv /tmp/s.csv; mkdir -p /boot/efi/EFI/BOOT; start_image efi /boot/efi/EFI/BOOT/BOOTX64.EFI /tmp/s.csv; ls -l /boot/efi/EFI/BOOT; bios $L; ls -l /boot/grub/i386-pc/*.img; df -h /boot/efi'
