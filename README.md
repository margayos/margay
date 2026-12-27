<img src="docs/site/img/preview.jpg" alt="MargayOS. Sharp. Light. Yours." width="100%">

# <img src="docs/site/img/icon.svg" width="48" align="top" alt=""> MargayOS

A light, private, Arch-based desktop for people who build things.

> [!WARNING]
> **Not ready to download yet.** MargayOS runs on its first real laptop, next to Windows. The first public version will be
> a test version: back up your files before you try it.

## What you get

- **Safe from the first start:** hardened kernel, firewall, AppArmor, encrypted DNS, a different device address on every
  network, no telemetry. Files from strangers open in a box, and the bar shows when a program uses the microphone or a
  camera. Full-disk encryption is one tick in the installer.
- **Light:** runs with 2 GB of memory. In our test installs it uses about 700 MB after login (500 MB on an old
  computer with the simpler desktop) and about 5 GB of disk. Old computers get a mode of their own.
- **Made for code:** compilers, containers and editors are included, and coding agents are one tick away. `margay-agent`
  runs an agent in a box where it can only change the project you give it, and can undo what it did.
- **Yours:** windows side by side or classic, ten colours, light or dark, two kernels, 78 optional apps. Choose in the
  installer, change it later in Settings, and take all of it to the next computer as one file.
- **Easy to undo:** an undo point before every update, and a repair tool on the USB stick.
- **Good at games:** Steam's parts, GameMode, MangoHud and a faster kernel.

## Guides

- [Installing](docs/install.md), also next to Windows and with Secure Boot
- [Using it](docs/using.md): updates, going back, coding agents, privacy
- [Building and testing](docs/building.md)
- [What changed](CHANGELOG.md)
- [Design decisions and limits](SPEC.md)

## Something wrong?

Open an issue. Include your computer's model: *Settings > About* shows it. For security problems, see
[SECURITY.md](SECURITY.md) and report them privately.

## Licence

[MIT](LICENSE) for MargayOS's own files: scripts, settings, theme and artwork. There are three exceptions:

- The patches in `patches/` follow the licence of the program they change (Calamares: GPL-3.0-or-later).
- The fonts are under the SIL Open Font License: [Dela Gothic One](branding/font/OFL.txt) and the
  [website's fonts](docs/site/fonts/LICENSES.txt).
- Every package on the ISO keeps its own licence, listed on an installed system in `/usr/share/licenses`.

MargayOS is based on Arch Linux and isn't affiliated with it.
