#!/bin/bash
# Runs INSIDE the Arch chroot as root (see build.sh). Builds /out/margayos-*.iso
#   make-iso.sh [--resume]
set -euo pipefail
shopt -s extglob
cd /margay
W=/work/build
KEYS=/margay/keys
# MARGAY_ZSTD=3 gives quick test builds
[[ ${1:-} == --resume ]] || rm -rf "$W"
mkdir -p "$W"

# ISO signing key: private half stays on the build machine
if [[ ! -f $KEYS/iso.key ]]; then
    install -d -m 0700 "$KEYS"
    openssl req -newkey rsa:2048 -nodes -new -x509 -sha256 -days 7300 \
        -subj "/CN=MargayOS ISO Signing Key/" -keyout "$KEYS/iso.key" -out "$KEYS/iso.crt"
    openssl x509 -outform DER -in "$KEYS/iso.crt" -out "$KEYS/iso.cer"
fi
pacman -Sy >/dev/null
# pacstrap runs pacman as PID 1 of a new namespace, where nobody reaps gpg: two zombies per signature,
# until fork fails with "GPGME error". Bash as PID 1 reaps them.
mkdir -p /tmp/reap
printf '#!/bin/bash\n/usr/bin/pacman "$@"\nexit $?\n' > /tmp/reap/pacman; chmod +x /tmp/reap/pacman
export PATH="/tmp/reap:$PATH"
rm -rf /tmp/shim; mkdir /tmp/shim
bsdtar -xf /home/builder/repo/shim-signed-*.pkg.tar.zst -C /tmp/shim usr/share/shim-signed

# Arch's sbat.csv lags behind GRUB's real level; see margay-secureboot
level=$(grub-mkimage -O x86_64-efi -p /boot/grub -o /tmp/sbat-probe.efi --sbat=/usr/share/grub/sbat.csv fat 2>&1 |
    sed -n 's/.*build-time Global SBAT level \([0-9]*\).*/\1/p')
[[ -n $level ]] || level=$(sed -n 's/^grub,\([0-9]*\),.*/\1/p' /usr/share/grub/sbat.csv)
sed "s/^grub,[0-9]*,/grub,$level,/" /usr/share/grub/sbat.csv > /tmp/sbat.csv
echo "GRUB SBAT level: $level"

# With a filled fs.lst, GRUB tries to load more file systems for every partition it can't read (BitLocker), and
# Secure Boot refuses each one with an error on the screen
rm -rf /tmp/grub-efi; cp -r /usr/lib/grub/x86_64-efi /tmp/grub-efi; : > /tmp/grub-efi/fs.lst

cp packages/margay-system/root/usr/share/grub/themes/margay/{theme.txt,background.jpg} archiso/grub/
chown --reference=archiso/grub archiso/grub/*

# Patch a copy of mkarchiso
python3 - <<'P'
s = open('/usr/bin/mkarchiso').read()
def sub(a, b, n=1):
    global s
    assert s.count(a) >= 1, a
    s = s.replace(a, b, n)
# GRUB must enforce shim's signature check, and needs every module built in (no loading under Secure Boot)
s = s.replace('        --disable-shim-lock \\\n', '').replace('--sbat=/usr/share/grub/sbat.csv', '--sbat=/tmp/sbat.csv').replace('ARCHISO_EFI', 'MARGAY_EFI')
sub('usbserial_pl2303 usbserial_usbdebug video xfs zstd)',
    'usbserial_pl2303 usbserial_usbdebug video xfs zstd gfxterm_background test true ls probe help '
    'chain memdisk tar bitmap bitmap_scale efi_gop search_fs_file crypto gcry_sha512)')
sub('    grub-mkstandalone -O "$grub_target"', '    grub-mkstandalone -d /tmp/grub-efi -O "$grub_target"')
# Secure Boot refuses fonts from the disk, so the menu's fonts travel inside the signed GRUB
fonts = ''.join(f' \\\n            "boot/grub/fonts/{f}=/margay/packages/margay-system/root/usr/share/grub/themes/margay/{f}"' for f in ('mono-16.pf2', 'mono-20.pf2', 'title-30.pf2'))
sub('"boot/grub/grub.cfg=${work_dir}/grub-embed.cfg"', '"boot/grub/grub.cfg=${work_dir}/grub-embed.cfg"' + fonts, 2)
# shim as BOOTX64.EFI, our signed GRUB behind it
sub('    # Create IA32 EFI binary for mixed-mode',
    '''    _msg_info "Secure Boot: signing GRUB and adding shim..."
    sbsign --key /margay/keys/iso.key --cert /margay/keys/iso.crt \\
        --output "${isofs_dir}/EFI/BOOT/grubx64.efi" "${isofs_dir}/EFI/BOOT/BOOTx64.EFI"
    install -m 0644 /tmp/shim/usr/share/shim-signed/shimx64.efi "${isofs_dir}/EFI/BOOT/BOOTx64.EFI"
    install -m 0644 /tmp/shim/usr/share/shim-signed/mmx64.efi "${isofs_dir}/EFI/BOOT/mmx64.efi"
    install -m 0644 /margay/keys/iso.cer "${isofs_dir}/ENROLL_THIS_KEY.cer"

    # Create IA32 EFI binary for mixed-mode''')
sub('    # Create a FAT image for the EFI system partition\n    _make_efibootimg\n',
    '    efiboot_files+=("${isofs_dir}/ENROLL_THIS_KEY.cer")\n    # Create a FAT image for the EFI system partition\n    _make_efibootimg\n')
sub('    install -d -m 0755 -- "${isofs_dir}/${install_dir}/boot/${arch}"\n',
    '''    install -d -m 0755 -- "${isofs_dir}/${install_dir}/boot/${arch}"
    local _k
    for _k in "${boot_dir}/vmlinuz-"*; do
        sbsign --key /margay/keys/iso.key --cert /margay/keys/iso.crt --output "$_k" "$_k"
    done
''')
# free the scratch disk as soon as the squashfs exists
# the package cache (3 GB) is not needed once everything is installed
sub('    _run_mksquashfs "${pacstrap_dir}"\n',
    '    rm -rf /var/cache/pacman/pkg/*\n    _run_mksquashfs "${pacstrap_dir}"\n    du -sxm --apparent-size "${pacstrap_dir}" | cut -f1 > /out/rootfs-size-mib.txt\n    [[ -n "${KEEP_ROOTFS:-}" ]] || { rm -rf --one-file-system -- "${pacstrap_dir}"; btrfs filesystem sync /work; fstrim /work; }\n')
open('/tmp/mkarchiso-margay', 'w').write(s)
P
grep -n 'uefi_arch=' -A6 /usr/bin/mkarchiso | head -8
bash -O extglob -n /tmp/mkarchiso-margay
time bash /tmp/mkarchiso-margay -v -w "$W" -o /out /margay/archiso
rm -rf "$W"; btrfs filesystem sync /work; fstrim /work
cd /out && sha256sum margayos-*.iso > SHA256SUMS && ls -lh && echo ISO_OK
