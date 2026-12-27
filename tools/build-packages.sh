#!/bin/bash
# Runs INSIDE the Arch chroot as root: builds our own packages for the ISO into /home/builder/repo. No key is needed for that, the ISO build
# takes them straight from this disk. Updates for installed systems come from tools/release.sh.
set -euo pipefail
need=(gtk3 thunar wayland wayland-protocols libpipewire libseccomp) # for the helpers and add-ons in margay-system
pacman -Q "${need[@]}" > /dev/null 2>&1 || pacman -Sy --noconfirm --needed "${need[@]}" > /dev/null
H=/home/builder; mkdir -p $H/repo $H/sources; rm -rf $H/own; cp -r /margay/packages $H/own
find $H/repo -maxdepth 1 ! -type d ! -name 'calamares-*.zst' -delete # calamares comes from build-aur.sh and takes long
chown -R builder: $H/own $H/repo $H/sources
for p in $H/own/*/; do su builder -c "cd $p && SRCDEST=$H/sources PKGDEST=$H/repo PKGEXT=.pkg.tar.zst makepkg -d --noconfirm"; done # -d: they only need each other
cd $H/repo; chown -R root: .; repo-add -q margay.db.tar.gz ./*.pkg.tar.zst; ls -la; echo PACKAGES_OK
