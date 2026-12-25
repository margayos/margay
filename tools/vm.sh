#!/usr/bin/env bash
# Boot an ISO or installed disk with the QEMU from the build chroot. Needs no root, only access to /dev/kvm.
#   tools/vm.sh <name> [--iso file] [--disk file] [--fw bios|uefi|sb] [--mem MB] [--boot d|c] [--gpu gl]   (gl: 3D, needed by Hyprland)
#   SIZE=2560x1600 tools/vm.sh ...   another screen size (standard: 1280x800; clicks keep using that scale)
#   RTC=localtime tools/vm.sh ...    hardware clock in local time, like a PC with Windows (standard: utc)
#   NVME=1 tools/vm.sh ...           the disk is an NVMe drive (nvme0n1p1) instead of vda1
#   STICK=file tools/vm.sh ...       one more USB stick, writable (a file under out/)
# Control it afterwards with tools/vmctl.py <name> ...
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; B="$(dirname "$REPO")"; R="$B/root.x86_64"
NAME="$1"; shift; X=${SIZE:-1280x800}; X="xres=${X%x*},yres=${X#*x}"
ISO= DISK= FW=uefi MEM=2048 BOOT= SHOW=(-display none -device "virtio-vga,$X")
while (($#)); do case $1 in
    --iso) ISO="$2" ;; --disk) DISK="$2" ;; --fw) FW="$2" ;; --mem) MEM="$2" ;; --boot) BOOT="$2" ;;
    --gpu) SHOW=(-vnc "unix:$B/out/vm/$NAME/vnc" -display egl-headless,rendernode=/dev/dri/renderD128 -device "virtio-vga-gl,$X") ;; esac; shift 2; done
V="$B/out/vm/$NAME"; mkdir -p "$V"; rm -f "$V/vnc"
# no bootindex without an ISO: with one, OVMF deletes boot entries made by the installer
A=(-name "$NAME" -machine q35,smm=on -accel kvm -cpu host -smp 2 -m "$MEM" -rtc "base=${RTC:-utc}" "${SHOW[@]}"
   -device virtio-tablet-pci -device virtio-keyboard-pci -device virtio-rng-pci
   -nic user,model=virtio-net-pci,id=net -audiodev "wav,id=a,path=$B/out/vm/$NAME/audio.wav" -device intel-hda -device hda-output,audiodev=a
   -qmp "unix:$B/out/vm/$NAME/qmp,server=on,wait=off" -serial "file:$B/out/vm/$NAME/serial.log" -daemonize
   -pidfile "$B/out/vm/$NAME/pid")
if [[ $FW != bios ]]; then
    code=OVMF_CODE.4m.fd; [[ $FW == sb ]] && code=OVMF_CODE.secboot.4m.fd
    [[ -f $V/vars.fd ]] || cp "${VARS:-$R/usr/share/edk2/x64/OVMF_VARS.4m.fd}" "$V/vars.fd"
    chmod u+w "$V/vars.fd"
    # secure flash needs the SMM firmware; with the plain build it silently loses NVRAM writes
    [[ $FW != sb ]] || A+=(-global driver=cfi.pflash01,property=secure,value=on)
    A+=(-drive "if=pflash,format=raw,unit=0,readonly=on,file=$R/usr/share/edk2/x64/$code"
        -drive "if=pflash,format=raw,unit=1,file=$B/out/vm/$NAME/vars.fd")
fi
# the ISO is attached as a USB stick, the way people will really boot it
[[ -z $ISO ]] || A+=(-device qemu-xhci -drive "if=none,id=usb,format=raw,readonly=on,file=$B/out/$ISO" -device usb-storage,drive=usb,bootindex=1)
[[ -z ${STICK:-} ]] || A+=(-device qemu-xhci,id=x2 -drive "if=none,id=stick,format=raw,file=$B/out/$STICK" -device "usb-storage,bus=x2.0,drive=stick,removable=on,serial=margay-stick")
if [[ -n $DISK ]]; then
    [[ -f $B/out/$DISK ]] || truncate -s 25G "$B/out/$DISK"
    A+=(-drive "if=none,id=hd,format=raw,discard=unmap,detect-zeroes=unmap,file=$B/out/$DISK" -device "$([[ ${NVME:-} ]] && echo nvme,serial=margay-test || echo virtio-blk-pci),drive=hd${ISO:+,bootindex=2}")
fi
Q="$R/usr/lib" # the chroot's QEMU with the chroot's own libraries
export __EGL_VENDOR_LIBRARY_DIRS="$R/usr/share/glvnd/egl_vendor.d" GBM_BACKENDS_PATH="$Q/gbm" LIBGL_DRIVERS_PATH="$Q/dri" QEMU_MODULE_DIR="$Q/qemu"
"$Q/ld-linux-x86-64.so.2" --library-path "$Q:$Q/pulseaudio" "$R/usr/bin/qemu-system-x86_64" -L "$R/usr/share/qemu" "${A[@]}"
echo "VM $NAME up ($FW, ${MEM} MB)"
