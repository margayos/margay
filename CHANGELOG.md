# Changelog

An installed MargayOS gets every update as it comes. A release is a new download for new computers, named after its date.

## First test version

*In the works*

### New since the last test build

- The name MargayOS, with new signing keys to match.
- A cat instead of an ordinary logo. It sleeps while the screen is locked, looks around during an update, and is happy
  when the update worked.
- Ten accent colours in the installer and in Settings.
- A new look for the start menu, the installer, the login and the lock screen.
- Wi-Fi in *Settings > Network, Bluetooth, sound*: choose a network, type its password, forget it, or join a hidden one.
  Without a network cable, the USB stick offers this first.
- The installer's last page explains the blue screen that Secure Boot shows after the restart.
- The Summary page lists every choice you made, and long texts are no longer cut off.
- `margay-rollback` shows a short, readable list of undo points.
- `tools/write-usb.sh` writes the USB stick on Linux. It offers USB drives only, and checks the stick by reading it back.

### Fixed

- The installer could crash when you clicked around quickly on the Partitions page.
- The colour chosen in the installer did not arrive on the desktop.
- The start menu lost its own fonts when Secure Boot was on.
- `margay-update` stopped when our own server could not be reached. Now it carries on with the rest.
- A keyboard layout chosen in the installer did not reach the desktop around it, so passwords could be typed with the
  wrong keys.
- The installer's text stood still while apps were downloading. Now it counts them.
- *Open Terminal Here* in the file manager did nothing.
- Claude Code no longer started after `margay-update`.

### Tested

In virtual machines, with the test build before these last four fixes:

- An installation with Secure Boot and an encrypted disk, next to a stand-in Windows. Every byte of the Windows
  partitions stayed the same.
- A signed update, going back to the undo point before it, and starting again after a missed blue screen.
- *Fix startup* in the repair tool on the USB stick, after deleting the start files.
- `tools/write-usb.sh` with a good stick, a bad one, one that is too small, and a damaged image.

### Before it goes public

- An installation on a real computer, next to a real Windows.
- A first update over the public update server.

## 25 December 2026

*Test build, never published*

### New

- An unlock screen of our own for encrypted disks. It tells you when the password is wrong, and lets you start Windows
  without unlocking the disk first.
- *Settings > Shortcuts* changes any shortcut and adds your own.
- Our own fixes now arrive as signed packages with `margay-update`.

### Tested

- Two complete installations: one on an old-style BIOS without internet, one with UEFI, Secure Boot and encryption, laid
  out like a laptop with Windows. The Windows partitions were the same afterwards, byte for byte.
- An update from a signed package server, and going back to an earlier undo point.
- The repair tool: deleted start files, a lost password, a broken update.

## 24 December 2026

*Test build, never published*

### New

- The Settings app, with one place for look, desktop, privacy, apps and updates.
- Easy mode, with overlapping windows and a taskbar.
- `margay-update`, with an undo point before every update and a weekly reminder.
- `margay-agent`, the box for coding agents.
- 78 optional apps in the installer.
- A repair tool on the USB stick.

### Tested

- An encrypted installation with UEFI that replaced another Linux, next to BitLocker partitions.
- Starting from the USB stick on an old-style BIOS.
- A computer with 2 GB of memory.
