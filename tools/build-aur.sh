#!/bin/bash
# Runs INSIDE the build box as root: brings its tools up to date and builds the installer (from the AUR, with our patches) for the ISO.
# build-packages.sh does the rest.
set -euo pipefail
pacman -Syu --noconfirm --needed archiso grub mtools dosfstools libisoburn squashfs-tools sbsigntools git edk2-ovmf qemu-base qemu-ui-egl-headless qemu-hw-display-virtio-{vga,gpu}{,-gl} mesa # from edk2 on: for tools/vm.sh
id builder > /dev/null 2>&1 || { useradd -m builder; echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder; } # makepkg refuses to run as root
install -d -o builder /home/builder/aur /home/builder/repo
cd /home/builder/aur
for p in calamares; do
    [ -d $p ] || su builder -c "git clone -q https://aur.archlinux.org/$p.git ~/aur/$p"
done
# MargayOS fixes, applied from prepare():
#  - partition legend text is hard-coded black: unreadable on a dark theme
#  - KPMcore 26 spells it "Btrfs"; these scripts compare with "btrfs"
#  - optional apps page: size of each app, running total, chosen apps on the summary page; single apps can be ticked from the start
#  - a page of its own for privacy and speed: the module margayform
#  - dual boot: never shrink a hibernated Windows, explain BitLocker, clearer choices
#  - summary page: shows the user, desktop, colour, kernel and browser too; long lines wrap. Apps page: full text on hover
#  - crash on the partitions page: it drew from the partitions while a second thread changed them
#  - last page: with Secure Boot on, explain the blue screen that comes after the restart
#  - progress text: show what a step is doing (long downloads looked frozen), in words people understand
#  - keyboards with a second layout (Russian, Greek...): set the key that switches between the two
#  - encrypted partitions: round the size, cryptsetup refuses some sizes otherwise
#  - disks: the ones inside the computer come first, and one that is too small can't be erased for nothing
# Raise REL after changing any of this.
REL=108
if ! grep -q "^pkgrel=$REL$" calamares/PKGBUILD; then
    git -c safe.directory='*' -C calamares checkout -q PKGBUILD
    # we need packagechooser for the browser page and netinstall for the apps page
    sed -i "/^    packagechooser$/d; s/^pkgrel=.*/pkgrel=$REL/; s/cmake --build build$/& -j3/" calamares/PKGBUILD
    cat >> calamares/PKGBUILD <<'P'
prepare() { # margay-fixes
  cd "$srcdir/$_pkgname-$pkgver"
  patch -p1 -i /margay/patches/calamares-dual-boot.patch
  patch -p1 -i /margay/patches/calamares-apps-page.patch
  patch -p1 -i /margay/patches/calamares-sidebar.patch
  patch -p1 -i /margay/patches/calamares-pages.patch
  patch -p1 -i /margay/patches/calamares-threads.patch
  patch -p1 -i /margay/patches/calamares-finish.patch
  patch -p1 -i /margay/patches/calamares-status.patch
  patch -p1 -i /margay/patches/calamares-keyboard.patch
  patch -p1 -i /margay/patches/calamares-luks-size.patch
  patch -p1 -i /margay/patches/calamares-apps-selected.patch
  patch -p1 -i /margay/patches/calamares-disks.patch
  cp -r /margay/patches/margayform src/modules/
  cd src/modules
  sed -i 's/setPen( Qt::black )/setPen( QColor( "#F3E6CF" ) )/' partition/gui/PartitionLabelsView.cpp
  sed -i -E 's/partition\["fs"\] (== "btrfs"|in \("btrfs")/partition["fs"].lower() \1/' {bootloader,fstab,grubcfg,initcpiocfg}/main.py
  [ "$(grep -l 'partition\["fs"\].lower() \(== "btrfs"\|in ("btrfs"\)' {bootloader,fstab,grubcfg,initcpiocfg}/main.py | wc -l)" = 4 ]
  grep -q F3E6CF partition/gui/PartitionLabelsView.cpp
}
P
    rm -f /home/builder/repo/calamares-*
fi
mkdir -p /home/builder/repo; chown -R builder: /home/builder
for p in calamares; do
    ls /home/builder/repo/$p-[0-9]*.pkg.tar.zst >/dev/null 2>&1 && continue
    # retry: slow links sometimes drop DNS mid-download
    for try in 1 2 3 4; do
        su builder -c "cd ~/aur/$p && PKGDEST=/home/builder/repo MAKEFLAGS=-j3 NINJAFLAGS=-j3 nice makepkg -sf --noconfirm --needed" && break
        [ $try = 4 ] && exit 1; sleep 10
    done
done
echo AUR_OK
