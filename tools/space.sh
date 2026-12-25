#!/bin/bash
# Inside the chroot: hand deleted scratch blocks back to the host disk.
btrfs filesystem sync /work; btrfs subvolume sync /work 2>/dev/null; fstrim -v /work
btrfs filesystem usage -m /work | grep -E "Device allocated|Used:|Free" ; du -m /var/lib/margay-work.img
du -shx /work/build/* 2>/dev/null; du -sh /var/cache/pacman/pkg /home/builder/aur; ls -la /work/build
