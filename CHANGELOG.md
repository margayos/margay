# Changelog

An installed MargayOS gets every update as it comes. A release is a new download for new computers, named after its date.

## First test version

*In the works*

### New since the last test build

- The name MargayOS, with new signing keys to match.
- A cat instead of an ordinary logo. It sleeps while the screen is locked, looks around during an update, and is happy
  when the update worked.
- Ten accent colours in the installer and in Settings, or any colour of your own. One that would be hard to see gets a little
  lighter or darker.
- A new look for the start menu, the installer, the login and the lock screen.
- The disk password screen and the start menu show their picture sharp, fitted to your screen.
- Wi-Fi in *Settings > Network and Bluetooth*: choose a network, type its password, forget it, or join a hidden one.
  Without a network cable, the USB stick offers this first.
- *Settings > Screens*: resolution, refresh rate, the size of everything, direction, and where several screens stand on
  your desk. A change goes back by itself after 15 seconds unless you confirm it.
- Projector or television: `SUPER + P` shows the same picture on every screen, or makes it a second desktop. It ends by itself when you unplug it.
- *Settings > Keyboard*: the layout, a second layout and the keys to switch, what Caps Lock does, and how fast a held key
  repeats. The login screen follows.
- **Night light** with a slider for its strength that you see at once. It comes on at your own times, or from sunset to
  sunrise in a city you choose. MargayOS works that out itself and asks nobody where you are.
- **A panel behind the bell in the bar** (or `SUPER + N`). It keeps the messages that came since you logged in, with *Clear
  all*, and has switches for Wi-Fi, Bluetooth, night light and *Do not disturb*, sliders for volume, microphone and
  brightness, and a volume for every app that plays something. It only runs while it is open.
- *Settings > Notifications*: do not disturb, also by itself at night, how long pop-ups stay and where, and which apps may
  pop up at all. An almost empty battery always shows.
- *Settings > Sound*: devices, volumes, and one volume for each app.
- Word files keep their lines and pages: fonts just as wide as Calibri, Cambria, Arial, Times New Roman and Courier New
  come with the system.
- Zoom is among the optional apps. The window that asks what to share in a video call has the colours of your desktop.
- Dark mode by itself: at your own times, or from sunset to sunrise.
- *Settings > Look*: the size of all text, how the wallpaper sits on the screen, a slideshow from a folder of your own, and a
  picture for the lock screen.
- *Settings > Mouse and touchpad*: speed of the pointer and of scrolling, scroll direction, left-handed buttons, tap to
  click, the swipe to the next workspace, and the pointer's size.
- *Settings > Desktop*: space between windows, borders, rounded corners, animations, transparency, blur and shadows.
- *Settings > Power*: separate times for the lock, a dark screen and sleep, what closing the lid and the power button do,
  and where charging stops, if your laptop has steps for that. Sleep waits while sound plays, or while a coding agent, an
  update or a build is at work in a terminal.
- *Settings > Time and language*: time zone, 12 or 24 hours, the date in the bar in the form you like, and seconds. Another
  language for the whole computer, and separately how dates and numbers are written. It offers the translations for
  Firefox, LibreOffice and others that the language needs, and the bar names days and months in it.
- *Settings > Apps and coding > Default apps*: what opens links, folders, PDFs, pictures, videos, music, text and archives.
- Everything comes up at a size that fits the screen, for example 125% on a 14 inch laptop. Before, Hyprland made most
  laptops too big and some projectors huge, and Sway and easy mode left everything tiny on very fine screens.
- Hyprland: X11 programs such as Steam are sharp at 125% and 150%, and full-screen games get the screen's real resolution.
- The installer's last page explains the blue screen that Secure Boot shows after the restart.
- The Summary page lists every choice you made, and long texts are no longer cut off.
- *Only encrypted lookups* in *Settings > Privacy and security*, on from the start: if a network blocks encrypted DNS,
  nothing is looked up unencrypted any more. A message asks you first, and your answer counts for that network only.
- AdGuard as a private DNS to choose. It blocks ads and trackers in every app, not only in the browser.
- If Windows or another system puts itself first when the computer starts, MargayOS asks at the next login whether it
  should go first again: *Yes*, *Ask me later* or *Never*. You can change your answer in *Settings > Power*.
- **Undo for coding agents.** `margay-agent` keeps a copy of the project from before each start. `margay-agent changes` shows
  what an agent did, and `margay-agent undo` brings everything back, deleted files too.
- A red sign in the bar while a program uses the microphone, a camera or the screen. A click tells you which one, and
  switches the microphone or camera off. Both have a switch in *Settings > Privacy and security*.
- **Open safely**, in the file manager's right-click menu, for files from strangers. They open in a box without internet
  that can't see your other files.
- USB lock: while the screen is locked, a USB device that this computer has never seen has to wait.
- *Settings > Desktop > Old computer mode*, for 4 GB of memory or less: the lightest tiling desktop, no animations, and
  browsers put tabs to sleep sooner. On every computer, Firefox now lets unused tabs sleep when memory runs low.
- *Settings > Bar*: what the bar shows, in which order, at the top or the bottom, and how high it is.
- The cat in the bar has moods: asleep when all is well, curious about updates, worried about a low battery, a full disk or
  an old backup.
- **Your setup as a file:** look, shortcuts, bar, privacy settings and the list of your apps. *Settings > Updates and undo*
  saves it and uses it on another computer, and the installer finds it on a USB stick.
- A new page in the installer, *Privacy and speed*: private DNS, network address, firewall, when the screen locks, USB lock
  and old computer mode, before the first start.
- MargayOS's own fixes come with `margay-update` too, signed by us. *Settings > Updates and undo* offers test versions, or
  switches them off.
- *Settings > Updates and undo* says whether everything is up to date or how many updates are ready, also right after an
  update. Before, it only showed the date of the last one, and that date stayed old until you opened Settings again.
- After an update of MargayOS itself, `margay-update` says when you need to log in again to see what is new.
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
- The file manager crashed when you ejected a drive that a program was still using. Now it shows which programs these are.
- Coding agents got no answer from `ls`, or waited for it forever.
- The button that makes the screen darker did nothing, and neither did scrolling down over the brightness in the bar. Now
  both work, also on old screens with only a few steps, and the screen never goes completely black.
- Claude Code no longer started after `margay-update`.
- *Install alongside* stopped with an error on some disks when encryption was ticked.
- Now and then two bars stood on top of each other after the login.
- A USB stick could stand first in the installer's list of disks, and was offered for erasing even when it was too small.
  Now the disks inside the computer come first, and a disk that is too small can't be erased.
- The installer did not find your setup file on a USB stick on computers that don't describe their USB ports, often older
  ones.
- A computer with a 16 GB disk was turned away, although the 15 GB that MargayOS needs are there.
- In the installer, a list opened again right after you picked something with Enter, and some lists cut their text off.
- The login screen did not know every key of the chosen keyboard, so a password with a letter such as ß, or with Russian
  letters, was refused. Now it types the same as the desktop, and Alt+Shift switches there too.
- On older computers, the installer could not switch to a second keyboard layout, such as Russian next to English.
- The repair tool on the USB stick now uses the keyboard of the installed system, so a new login password fits.
- *Copy files off* in the repair tool did not open the file manager.
- *Fix startup* in the repair tool asked for a disk on old computers and also listed things that are none, even the USB stick.
  Now it knows the disk and only asks when there are several. When something fails, it no longer says *Done*.
- The *Public* folder stayed blue in every other accent colour.
- Encrypted DNS went out unencrypted without a word when a network blocked it, and a network could pretend to be Quad9.
- Mullvad is no longer a choice for private DNS. It closed that service in November 2026, so lookups went out unencrypted.
- `margay-rollback` could bring back the wrong state when an earlier try had been cut off.
- After a power cut during an update, `margay-update` refused to work until a leftover file was deleted by hand.
- Screen recordings always contained your microphone, without saying so, and never the sound of the computer. Now a menu
  asks: *Sound of the computer*, *No sound* or *Microphone*. If a recording fails, you are told.
- In the box for coding agents, every agent and every other command could read the logins of all agents. Now each agent
  sees only its own, and other commands see none.
- One touch of the power button switched the computer off at once. Now it opens the power menu.
- In Hyprland, the lower edge of the bar flickered at 125% and some other sizes whenever a pop-up came or went.
- Cline, Kilo and Vibe had to log in again every time they started in the box.
- The keys for calculator, screens, search and lock, which many laptops have, did nothing.
- Photos from iPhones (HEIC) and newer kinds of pictures (AVIF, JPEG XL) did not open in the image viewer.
- Wi-Fi never learned which country you are in, so many Wi-Fi cards were slow to find 5 GHz networks. Now it follows the
  time zone.
- `margay-update` asked for a restart only after a new kernel, not after other core parts such as graphics drivers.
- The list of open windows could pick the wrong one if a title had a line break.
- In Hyprland, letting a window float (SUPER + V) made it as large as the screen and pushed it over the edge. Now it gets a
  comfortable size in the middle, and a size you choose yourself is kept.
- In Sway, sending a window to another workspace now takes you there too, as in the other desktops.
- The clipboard history no longer shows technical labels. A copied picture is simply called *Picture*.
- On systems in other languages, screenshots and recordings went into an extra folder with an English name.
- The first start after an update is about a second faster on an SSD, and more on old hard disks.
- After a visit to light mode, the desktop no longer got the improvements that come with updates.
- Ctrl+C now stops the whole update. Before, it only stopped the step that was running.
- When you add an app, the question whether to go on could appear before the list of what gets installed.
- With update reminders switched off, the cat in the bar could go on telling you about updates.
- Answering *no* when an app was about to be removed left its service switched off, for example a VPN.
- *Private DNS is blocked here* was shown even if you had chosen the DNS of the network yourself.
- SUPER + B did not open the web browser chosen in Settings.
- A wallpaper of your own disappeared after a colour change if its file name contained a colour code, such as E5A63F.
- *Start at login* showed some apps as on that were switched off, and the list of keyboard layouts began with an empty line.
- A screen size you were only trying out could stay if Settings closed in the middle of it.
- The keys for the start menu, the power menu and the screen tools now close the menu when you press them again.
- The sign for a running screen recording comes and goes at once, and the bar has less to do.
- The part of Settings that works with administrator rights refuses made-up keyboard names.
- The power menu offered sleep and a restart into the firmware settings on computers that can't do that.
- Settings cut off long choices, and next to a long note only "…" was left of them. Now you can read all of it, also in a small
  window and with large text.

### Tested

On a real laptop with a 14 inch screen and Intel graphics:

- An installation from the USB stick, with Secure Boot and an encrypted disk, next to a Windows locked with BitLocker.
  Windows still starts normally.
- Wi-Fi, Bluetooth, sound, the camera, the touchpad, the brightness buttons, sleep, the battery display, and the size of
  everything on the screen.
- A whole day without a restart, with coding agents at work, and not a single failed service.
- Two updates over the public update server, started from Settings, one of them with a new kernel.
- The USB lock with a device it had never seen, and the switch that turns the camera off.

In virtual machines:

- An installation with Secure Boot and an encrypted disk, next to a stand-in Windows. Every byte of the Windows
  partitions stayed the same.
- A signed update, going back to the undo point before it, and starting again after a missed blue screen.
- The same with *Install alongside*: Windows was shrunk to half its size and kept every file.
- An old-style computer: BIOS, 2 GB of memory, no 3D graphics, encrypted, with easy mode. It uses 550 MB of memory after
  the login.
- German and Russian keyboards, from the installer through the login to the desktop.
- The repair tool on the USB stick: starting again after the start files were deleted, a new login password, and copying
  files off.
- `tools/write-usb.sh` with a good stick, a bad one, one that is too small, and a damaged image.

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
- 79 optional apps in the installer.
- A repair tool on the USB stick.

### Tested

- An encrypted installation with UEFI that replaced another Linux, next to BitLocker partitions.
- Starting from the USB stick on an old-style BIOS.
- A computer with 2 GB of memory.
