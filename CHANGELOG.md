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
