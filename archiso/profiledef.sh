#!/usr/bin/env bash
# shellcheck disable=SC2034
# MargayOS archiso profile

iso_name="margayos"
iso_label="MARGAY_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="MargayOS"
iso_application="MargayOS Live/Install"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux' 'uefi.grub')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
# zstd: ~10% bigger than xz but much faster to decompress on old CPUs (snappier live session + install)
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' "${MARGAY_ZSTD:-19}" '-b' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/usr/local/bin/"]="0:0:755"
)
