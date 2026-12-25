#!/usr/bin/env bash
# Make a disk image laid out like a Windows PC, to test dual booting (no Microsoft code in it).
#   tools/mock-windows.sh <pwfile> <image under out/> [gpt|mbr] [plain|free|bitlocker|bitlocker-free|hibernated|laptop]
#     laptop: EFI, BitLocker Windows, BitLocker data, Ubuntu (ext4), recovery: for "Replace a partition"
#   tools/mock-windows.sh <pwfile> <image under out/> laptop <file from sfdisk -d>
#     the same, but with the exact layout and size of a real computer (the empty space costs nothing)
#     EFI_LABEL=, RE_LABEL= and UBUNTU_VERSION= set the names it shows
#   tools/mock-windows.sh <pwfile> <image under out/> check     compare the data with what was written
# "Windows" starts as an EFI shell that prints a line; on mbr it is the
# boot sector mkfs.ntfs writes, which says "This is not a bootable disk".
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; B="$(dirname "$REPO")"
PW="$1"; IMG="$B/out/$2"; TABLE="${3:-gpt}"; KIND="${4:-plain}"
LAYOUT=; [[ $TABLE != laptop ]] || LAYOUT=$(cat "$KIND")
sudo -S -p '' unshare -m env LAYOUT="$LAYOUT" EFI_LABEL="${EFI_LABEL:-}" RE_LABEL="${RE_LABEL:-}" UBUNTU_VERSION="${UBUNTU_VERSION:-}" bash -s "$IMG" "$TABLE" "$KIND" "$B" < <(cat "$PW"; echo; cat <<'ROOT'
set -euo pipefail
IMG=$1 TABLE=$2 KIND=$3 B=$4
sums() { # of partitions 2, 3, 4 and 6, reading only the parts of the image that hold data
    sync "$IMG"; sfdisk -J "$IMG" | python3 -c '
import hashlib, json, os, sys
f = os.open(sys.argv[1], os.O_RDONLY); B = 1 << 20; zero = bytes(B)
for p in json.load(sys.stdin)["partitiontable"]["partitions"]:
    n = int(p["node"][len(sys.argv[1]):].lstrip("p")); at = p["start"] * 512; end = at + p["size"] * 512; h = hashlib.sha256()
    if n not in (2, 3, 4, 6): continue
    while at < end:
        try: d = os.lseek(f, at, os.SEEK_DATA)
        except OSError: break
        at = max(at, d - (d - p["start"] * 512) % B)
        if at >= end: break
        b = os.pread(f, min(B, end - at), at)
        if b != zero[:len(b)]: h.update(b"%d:" % (at - p["start"] * 512) + b)
        at += len(b)
    print(n, h.hexdigest())' "$IMG"
}
M=$(mktemp -d); trap 'cd /; umount "$M" 2>/dev/null || true; [ -z "${L:-}" ] || losetup -d "$L"; rmdir "$M"' EXIT
if [[ $TABLE == check ]]; then
    L=$(losetup -Pf --show --read-only "$IMG"); udevadm settle
    sfdisk -l "$L" | sed 1,7d; lsblk -no NAME,SIZE,FSTYPE,LABEL "$L"
    for p in "$L"p*; do
        case $(blkid -po value -s TYPE "$p" || true) in
            ntfs) ntfs-3g -o ro "$p" "$M"
                  [[ ! -f $M/sums.txt ]] || (cd "$M" && sha256sum --quiet -c sums.txt && echo "$p: every Windows file is unchanged")
                  umount "$M" ;;
            vfat) mount -o ro "$p" "$M"; (cd "$M" && find . -type f | sort; [[ ! -f esp-sums.txt ]] || sha256sum --quiet -c esp-sums.txt && echo "$p: Windows boot files unchanged"); umount "$M" ;;
        esac
    done
    if [[ -f $IMG.sums ]]; then # laptop: compare the partitions the installer must leave alone, byte by byte
        sums | cmp -s - "$IMG.sums" && echo "Partitions 2, 3, 4 and 6: every byte unchanged" || { echo "CHANGED: partition 2, 3, 4 or 6"; bad=1; }
        keep() { grep -E 'p[12346] :' | sed 's/loop[0-9]*//'; }
        cmp -s <(sfdisk -d "$L" | keep) <(keep < "$IMG.table") && echo "Partition table: the others kept their place and ID" || { echo "CHANGED: partition table"; bad=1; }
    fi
    exit ${bad:-0}
fi
[[ ! -e $IMG ]] || { echo "$IMG exists"; exit 1; }
[[ $TABLE != laptop ]] || KIND=laptop
if [[ $KIND == laptop ]]; then
  EFI=SYSTEM REC=Recovery UBUNTU=26.04
  if [[ $TABLE == laptop ]]; then
    truncate -s $((($(sed -n 's/^last-lba: //p' <<< "$LAYOUT") + 34) * 512)) "$IMG"
    sed -E '/^(label-id|device):/d; s/ uuid=[0-9A-Fa-f-]+,?//; s/, *$//' <<< "$LAYOUT" | sfdisk -q "$IMG"
    EFI=${EFI_LABEL:-SYSTEM} REC=${RE_LABEL:-Recovery} UBUNTU=${UBUNTU_VERSION:-26.04.1}
  else
    truncate -s 30G "$IMG"
    sgdisk -n 1:0:+260M -t 1:EF00 -c 1:"EFI system partition" -n 2:0:+16M -t 2:0C01 -c 2:"Microsoft reserved partition" \
        -n 3:0:+4G -t 3:0700 -c 3:"Basic data partition" -n 4:0:+300M -t 4:0700 -c 4:"Basic data partition" \
        -n 5:0:+24G -t 5:8300 -n 6:0:+500M -t 6:2700 "$IMG" >/dev/null
  fi
    L=$(losetup -Pf --show "$IMG"); udevadm settle
    mkfs.vfat -F32 -s1 -n $EFI "${L}p1" >/dev/null; mount "${L}p1" "$M"; mkdir -p "$M"/EFI/{Microsoft/Boot,Boot,ubuntu}
    for f in Microsoft/Boot/bootmgfw.efi Boot/bootx64.efi ubuntu/shimx64.efi ubuntu/grubx64.efi; do head -c 1M /dev/urandom > "$M/EFI/$f"; done
    { printf regf; printf 'Windows 11' | iconv -t UTF-16LE; head -c 20000 /dev/urandom; } > "$M/EFI/Microsoft/Boot/BCD"; head -c 25M /dev/urandom > "$M/EFI/Microsoft/Boot/fonts.bin"
    root=$(cat /proc/sys/kernel/random/uuid) # the way Ubuntu writes it: the start menu must leave a replaced Ubuntu out
    printf 'search.fs_uuid %s root \nset prefix=($root)%s\nconfigfile $prefix/grub.cfg\n' "$root" "'/boot/grub'" > "$M/EFI/ubuntu/grub.cfg"
    (cd "$M" && find EFI -type f -exec sha256sum {} + > esp-sums.txt); umount "$M"
    for p in 3 4; do head -c 64M /dev/urandom | dd of="${L}p$p" bs=1M status=none; python3 - "${L}p$p" <<'PY'
import sys, uuid
with open(sys.argv[1],'r+b') as f:
    s = bytearray(512); s[0:11] = b"\xeb\x58\x90-FVE-FS-"; s[11:13] = (512).to_bytes(2,'little'); s[13] = 8
    s[160:176] = uuid.UUID("4967d63b-2e29-4ad8-8399-f6a339e3d001").bytes_le
    for i in range(3): s[176+8*i:184+8*i] = (0x2000000*(i+1)).to_bytes(8,'little')
    s[510:512] = b"\x55\xaa"; f.write(s)
    for i in range(3):
        f.seek(0x2000000*(i+1)); f.write(b"-FVE-FS-" + (64).to_bytes(2,'little') + (2).to_bytes(2,'little') + bytes(500))
PY
    done
    mkfs.ext4 -q -F -U "$root" "${L}p5"; mount "${L}p5" "$M"; mkdir -p "$M"/{etc,boot/grub,usr/lib,home/me,bin,lib}
    printf 'NAME="Ubuntu"\nID=ubuntu\nPRETTY_NAME="Ubuntu %s LTS"\nVERSION_ID="%s"\n' $UBUNTU ${UBUNTU%.?} | tee "$M/etc/os-release" > "$M/usr/lib/os-release"
    printf 'DISTRIB_ID=Ubuntu\nDISTRIB_RELEASE=%s\nDISTRIB_DESCRIPTION="Ubuntu %s LTS"\n' ${UBUNTU%.?} $UBUNTU > "$M/etc/lsb-release"
    touch "$M/boot/grub/grub.cfg" "$M/boot/vmlinuz-6.14.0-28-generic" "$M/lib/ld-linux.so.2" "$M/bin/sh"; umount "$M"
    mkfs.ntfs -q -Q -F -p "$(cat "/sys/class/block/${L##*/}p6/start")" -H 255 -S 63 -L $REC "${L}p6"
    sums > "$IMG.sums"; sfdisk -d "$L" > "$IMG.table"; chmod 644 "$IMG".{sums,table}; chown "$(stat -c %u:%g "$B/out")" "$IMG"
    lsblk -no NAME,SIZE,FSTYPE "$L"; exit
fi
truncate -s 60G "$IMG"
end=58G; [[ $KIND != *free ]] || end=30G
if [[ $TABLE == gpt ]]; then
    sgdisk -n 1:0:+100M -t 1:EF00 -c 1:"EFI system partition" -n 2:0:+16M -t 2:0C01 -c 2:"Microsoft reserved partition" \
        -n 3:0:$end -t 3:0700 -c 3:"Basic data partition" -n 4:59G:+700M -t 4:2700 "$IMG" >/dev/null
    C=3 REC=4
else
    printf '%s\n' 'label: dos' "2048,100M,7,*" ",$((${end%G} - 1))G,7" "$((59*2097152)),700M,27" | sfdisk -q "$IMG"
    C=2 REC=3
fi
L=$(losetup -Pf --show "$IMG"); udevadm settle
ntfs() { mkfs.ntfs -q -Q -F -p "$(cat "/sys/class/block/${L##*/}p$1/start")" -H 255 -S 63 -L "$2" "${L}p$1"; }
bcd() { printf 'regf'; printf 'Windows 11' | iconv -t UTF-16LE; head -c 20000 /dev/urandom; }
if [[ $TABLE == gpt ]]; then
    mkfs.vfat -F32 -s1 -n SYSTEM "${L}p1" >/dev/null; mount "${L}p1" "$M"
    mkdir -p "$M"/EFI/{Microsoft/Boot,Boot}
    efi_shell() { ls "$B"/root.x86_64/var/cache/pacman/pkg/edk2-shell-*.pkg.tar.zst 2>/dev/null | tail -1; }
    pkg=$(efi_shell) || { # an ISO build empties the download folder
        "$B/root.x86_64/usr/bin/arch-chroot" "$B/root.x86_64" pacman -Sw --noconfirm edk2-shell </dev/null >/dev/null
        pkg=$(efi_shell) || { echo "The EFI shell could not be downloaded into the build chroot (package edk2-shell)"; exit 1; }; }
    tar --zstd -xOf "$pkg" usr/share/edk2-shell/x64/Shell_Full.efi > "$M/EFI/Microsoft/Boot/bootmgfw.efi"
    cp "$M/EFI/Microsoft/Boot/bootmgfw.efi" "$M/EFI/Boot/bootx64.efi"
    bcd > "$M/EFI/Microsoft/Boot/BCD"; head -c 25M /dev/urandom > "$M/EFI/Microsoft/Boot/fonts.bin"
    printf '@echo -off\r\ncls\r\necho "*** WINDOWS STAND-IN STARTED ***"\r\nbcfg boot dump\r\n' > "$M/startup.nsh"
    (cd "$M" && find EFI startup.nsh -type f -exec sha256sum {} + > esp-sums.txt); umount "$M"
else
    ntfs 1 "System Reserved"; ntfs-3g "${L}p1" "$M"
    mkdir "$M/Boot"; bcd > "$M/Boot/BCD"; head -c 400K /dev/urandom > "$M/bootmgr"
    (cd "$M" && sha256sum bootmgr Boot/BCD > sums.txt); umount "$M"
fi
if [[ $KIND == bitlocker* ]]; then
    # just enough of a BitLocker header for blkid: signature, volume GUID, metadata block
    python3 - "${L}p$C" <<'PY'
import sys, uuid
with open(sys.argv[1],'r+b') as f:
    s = bytearray(512); s[0:11] = b"\xeb\x58\x90-FVE-FS-"; s[11:13] = (512).to_bytes(2,'little'); s[13] = 8
    s[160:176] = uuid.UUID("4967d63b-2e29-4ad8-8399-f6a339e3d001").bytes_le
    for i in range(3): s[176+8*i:184+8*i] = (0x2000000*(i+1)).to_bytes(8,'little')
    s[510:512] = b"\x55\xaa"; f.write(s)
    for i in range(3):
        f.seek(0x2000000*(i+1)); f.write(b"-FVE-FS-" + (64).to_bytes(2,'little') + (2).to_bytes(2,'little') + bytes(500))
PY
else
    ntfs $C Windows; mount -t ntfs3 "${L}p$C" "$M" # ntfs-3g can't fallocate
    mkdir -p "$M"/{Windows/System32,Users/me/Documents,"Program Files"}
    for i in $(seq 1 ${LIBS:-60}); do head -c 3M /dev/urandom > "$M/Windows/System32/lib$i.dll"; done
    # leave some data at the far end, so shrinking has to move it
    size=$(($(df --output=avail -B1M "$M" | tail -1) - 600))
    fallocate -l "${size}M" "$M/filler"
    for i in $(seq 1 40); do head -c 5M /dev/urandom > "$M/Users/me/Documents/photo$i.jpg"; done
    rm "$M/filler"
    (cd "$M" && find Windows Users -type f -exec sha256sum {} + > sums.txt)
    if [[ $KIND == hibernated ]]; then { printf hibr; head -c 1M /dev/zero; } > "$M/hiberfil.sys"; fi
    umount "$M"
fi
ntfs $REC Recovery
chown --reference="$B/out" "$IMG" # the VMs run without root
sync; lsblk -no NAME,SIZE,FSTYPE,LABEL "$L"; echo "MOCK_OK $(du -h "$IMG" | cut -f1)"
ROOT
)
