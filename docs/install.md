# Installing MargayOS

You need a USB stick of 8 GB or more, about an hour, and a 64-bit PC with at least 2 GB of memory and 15 GB of free disk
space.

## 1. Before you start

- **Back up your files** to another drive. Any installer that changes disks can go wrong.
- **Keeping Windows?** Save your BitLocker recovery key first: sign in at https://aka.ms/myrecoverykey and write it
  down. Changing how the computer starts can make Windows ask for it once.
- In Windows, hold *Shift* while you click *Shut down*. A normal shutdown keeps the disk in use (Fast Startup).

## 2. Make the USB stick

1. Put the ISO and `SHA256SUMS` in one folder and check the download: `sha256sum -c SHA256SUMS`.
2. Write the ISO to the stick. **This erases the stick.**
   - Windows: Rufus, in *DD mode*, or balenaEtcher.
   - Linux: `sudo dd if=margayos-<date>-x86_64.iso of=/dev/sdX bs=4M status=progress oflag=sync`.
     Find the right `/dev/sdX` with `lsblk`: the wrong one erases that disk.
   - Linux, the safer way: our script [write-usb.sh](../tools/write-usb.sh). It offers USB drives only, and checks the
     stick afterwards.

## 3. Try it

Start the computer from the stick (often F12, F9 or Esc right after switching it on). Check Wi-Fi, sound, the touchpad
and sleep. Without a network cable, it offers you Wi-Fi first. Nothing on your computer changes until you install.

**Secure Boot on?** The first start shows a blue screen with an error. Press Enter on *OK*, then any key within
10 seconds. Choose *Enroll key from disk*, `MARGAY_EFI`, `ENROLL_THIS_KEY.cer`, *Continue*, *Yes*, *Reboot*.

## 4. Install

Open the installer and follow the pages.

![The first page of the installer, with the list of steps on the left and a choice of language.](site/img/shots/install-welcome.webp)

On *Partitions*, look at the disk at the top first. The disks inside your computer come first in that list; USB drives and
memory cards say what they are. Then choose one:

| Choice | What happens |
|---|---|
| **Install alongside** | Shrinks Windows or another Linux and uses the space that frees up. Drag the divider to choose how much. Windows needs at least 18 GB free for this. |
| **Use free space or one partition** | Click the grey *Free Space* to use empty space. Clicking a partition instead **erases that partition**. |
| **Erase disk** | Removes everything, Windows included. |

![The Partitions page with Install alongside and Encrypt system chosen. Two bars show the disk before and after, with Windows made smaller.](site/img/shots/install-disk.webp)

Tick *Encrypt system* if a thief shouldn't be able to read your files. The *Summary* page shows every change before it
happens. Read it, then press *Install*.

![The Summary page: time zone, keyboard, and the disk before and after.](site/img/shots/install-summary.webp)

*Privacy and speed* is fine as it is. It also has *Old computer mode*, which is on already when there is little memory.

![The Privacy and speed page: private DNS, network address, firewall, when the screen locks, USB lock and Old computer mode.](site/img/shots/install-privacy.webp)

**Moving from another computer with MargayOS?** Save your setup there with *Settings > Updates and undo > Your setup as a
file*, and put it on any USB stick. The installer finds it, asks, and starts with your choices. The first login adds your
shortcuts, your bar and the rest.

**Windows can't be shrunk?** The installer says why. Two common reasons:

- **BitLocker or device encryption**, on by default on many Windows 11 PCs. Only Windows can shrink it: open Disk
  Management, right-click `C:`, choose *Shrink Volume*, free at least 20 GB (40 GB is better) and leave it empty. Then
  pick *Use free space* in our installer.
- **Windows wasn't completely shut down.** See step 1.

## 5. Optional apps

The installer offers 78 apps in 13 groups. *Developer tools* and *Gaming parts* are on the stick and already ticked:
untick them for a smaller system. The rest needs internet. The page adds up the size and warns above 15 GB.

![The Apps page: groups with tick boxes and sizes. Three coding tools are ticked, and the total is shown below the list.](site/img/shots/install-apps.webp)

If a download fails, the installation carries on. The first login tells you which apps are missing and how to add them.
*Settings > Apps and coding* has the same list later.

## 6. First start

- **Secure Boot on?** The blue screen comes back once: *Enroll MOK*, *Continue*, *Yes*, password `margay`. It waits only
  10 seconds. If you miss it, the next start says *Verification failed*: press Enter, then any key. Choose *Enroll key
  from disk*, the computer's own disk (its name often starts with `SYSTEM`), then `EFI/`, `margay/`, `MOK.cer`.

  ![The blue screen, with a menu of four choices: Continue boot, Enroll MOK, Enroll key from disk, Enroll hash from disk. Enroll MOK is selected.](site/img/shots/install-key.webp)

- The start menu lists your other systems and waits 10 seconds. With an encrypted disk, press Enter without a password
  to get to Windows.
- Does the computer start Windows straight away? Windows sometimes puts itself first. Choose *MargayOS* once in the
  computer's own boot menu. After you log in, a window asks whether MargayOS should go first again, now and whenever
  this happens.

## If something goes wrong

Start the USB stick again and choose **Repair an installed MargayOS**. It also opens encrypted disks, with your password.
It can undo an update, repair the start menu, set a new password or copy your files to another drive.

The installer's own report is in `/var/log/margay-install.log`.
