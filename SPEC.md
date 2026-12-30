# MargayOS — design spec (source of truth)

Arch-based, rolling, built with **archiso**. Tagline: *"Sharp. Light. Yours."*

## Priorities
1. **Security, privacy, performance, light weight and development**, all equal. Target: under 500 MB of memory after
   login, works with 2 GB and old graphics; developer tools and coding agents are part of the system, not an extra.
2. **Customisable at every step.** Whatever the installer asks can be changed later in Settings, and the user's own
   config files always win.
3. Gaming.

## Hard limits
- ISO must fit an 8 GB USB (target ISO ≤ 4 GB).
- Installed system ≤ 15 GB (target ~7–9 GB).

## Core choices
| Area | Choice |
|---|---|
| Kernel | `linux-hardened` ("Safer") or `linux-zen` ("Faster"), chosen in the installer and in Settings; both stay installed. Hardened is the default (unprivileged userns ENABLED via sysctl `kernel.unprivileged_userns_clone=1` so Steam/Flatpak/rootless Podman work) |
| Boot | Hybrid BIOS+UEFI ISO; GRUB on installed system; Secure Boot via shim + self-signed MOK |
| Dual boot | Installs next to Windows or another Linux (shrink, free space or replace a partition), shared EFI partition; other systems started through UEFI BootNext so BitLocker stays happy; never shrinks a hibernated Windows; clock in local time beside Windows |
| FS | Btrfs, subvols `@ @home @log @pkg @snapshots @flatpak @containers @docker @libvirt`, zstd:1 compression, snapper + grub-btrfs, `margay-rollback` |
| Swap | zram (zram-generator, ram/2, zstd), no swap partition |
| Session | Tiling: **Hyprland**, or **Sway** on old GPUs / no GLES3. **Easy mode: labwc**, with title bars and a taskbar. Login: **greetd + tuigreet** (session picker) |
| Bar/UI | waybar, fuzzel (launcher), mako (notifications), swaylock/hyprlock, hypridle, swaybg, polkit-gnome, grim+slurp, wl-clipboard, cliphist |
| Apps | foot (terminal), Thunar, mpv, imv, zathura, Firefox (hardened prefs + uBlock Origin), pavucontrol, blueman; Wi-Fi is a page in our Settings (libnm), nm-connection-editor does VPN and details |
| Settings | `margay-settings` (GTK 4), which calls small commands: `margay-look`, `margay-admin` (root, through polkit), `margay-update`, `margay-app`, `margay-tools`, `margay-screen` |
| Screens and keyboard | One way for all three desktops. Screens: kanshi carries out what *Settings > Screens* saved, `wlr-randr` only reads (Hyprland listens to one program at a time). The same picture on a projector: `wl-mirror` through `margay-mirror`, while kanshi rests. Until something is saved, `margay-screens start` picks the size from the screen's dots per inch. Keyboard: the system's own setting (`localectl`), read again at every reload; `ckbcomp` turns it into the login screen's table |
| Audio | pipewire + wireplumber |
| Shell | zsh + starship + zsh-autosuggestions + zsh-syntax-highlighting |
| Dev | git, base-devel, gcc, clang, python, nodejs, npm, rust, podman, distrobox, uv, tmux, flatpak (+Flathub). Coding agents installed per user, without root: `margay-tools`; boxed with bubblewrap: `margay-agent`, which copies the project before each start (`changes`, `undo`; reflinks on Btrfs, outside the box) |
| Gaming | steam, gamemode, mangohud, vulkan drivers + lib32; NVIDIA proprietary driver on ISO, kept only on GTX 16xx / RTX 20xx and newer; older cards use nouveau |
| Security | LUKS2 full-disk encryption offered in the installer (Argon2id, 256 MB; GRUB unlocks `/boot` itself in about 2 s; TRIM passes through by default, switch in Settings), ufw (deny incoming), AppArmor, NetworkManager MAC randomization, systemd-resolved DNS-over-TLS (Quad9, strict: unencrypted only on a network the user allowed it for, switch in Settings), hardened sysctl, no telemetry |
| Microphone, camera, screen | `margay-privacy-watch` (PipeWire and `/dev/video*`) shows a sign in the bar; recording the loudspeakers doesn't count. Camera off = the USB camera is not authorized, also after a restart |
| Files from strangers | `margay-open-safely`: bubblewrap without network, home, D-Bus and graphics chip, seccomp, a Wayland connection without screenshots and clipboard (security-context), half the memory at most; sound leaves through a one-way pipe |
| USB lock | While the screen is locked, new USB devices are not authorized (`margay-guard`); devices known to this computer are let in |
| Setup file | `margay-setup`: JSON, `*.margay`. Only known names in the right form are read; lines that look like passwords are not saved; the installer takes its defaults from it, the rest follows at the first login |
| Optional apps | 79 apps in 13 groups on a skippable installer page (`netinstall`); the developer and gaming parts of the image are ticked and get removed if unticked, the rest is not ticked; Arch repositories first, Flathub where Arch has none; downloaded at install time; a failed download never stops the installation; page warns above 15 GB |
| Updates | `margay-update`: undo point, Arch news, packages, Flatpaks, coding tools, clean-up. Weekly reminder. Our own packages come from GitHub releases that can't be changed afterwards, one repository for the test channel, one for everybody (`tools/release.sh`). Every system trusts a signing key and a spare that is kept offline (`tools/keys.sh`). When our part is down or not signed by us, it is left out and Arch's updates go on |
| Low-RAM | earlyoom, no tracker/indexers, no plymouth, `vm.swappiness=100` w/ zram. *Old computer mode* (`/etc/margay/lite`, preset by the installer up to about 4 GB): Sway, no animations, zram as big as the memory, browser tabs unload sooner |
| Installer | Calamares, branded; choice pages for desktop, colour (ten), kernel, privacy and speed (our own module `margayform`), browser (Firefox default; LibreWolf / Chromium / Brave / none) and apps; login without password as a tick box; the summary page lists every choice; the last page explains the Secure Boot screen that follows. Offline with a Wi-Fi card, the live session offers the network list first |

## Palette ("Margay Night")
| Token | Dark | Light | Use |
|---|---|---|---|
| bg | `#0E0D0C` | `#FAF5EC` | base background |
| surface | `#1E1713` | `#F1E8D9` | panels, bar, side lists |
| overlay | `#33281F` | `#DDCFB8` | controls, inactive borders, hover |
| muted | `#B8A78D` | `#6E5F4B` | secondary text |
| faint | `#8A7A63` | `#7A694F` | switched-off items |
| text | `#F3E6CF` | `#231A12` | primary text |
| **accent** | `#E5A63F` | darkened until it stands out (`#AE7E2F`) | "ochre", the default; nine others in the installer and Settings, any colour with `margay-look accent "#hex"` |
| second accent | `#B4472A` | `#B4472A` | "rust": end of the border gradient, pressed; for other accents a darker version of them |
| urgent | `#FF6154` | `#C22F2F` | errors only |

Text on the accent is always dark (`#100E0B`, contrast 5 to 12). Full lists, terminal colours included: `margay-look`. Folder icons
get the exact accent colour.

Font: **Inter** (UI) + **JetBrains Mono** (terminal, bar), symbols from Symbols Nerd Font, Chinese, Japanese and Korean from Source Han
Sans. **Dela Gothic One** only for the name in artwork. Icons: Papirus. Cursor: Bibata-Modern-Classic (fallback Adwaita). Corners: 10 px.
Gaps: 6/10. Border 2 px accent gradient `#E5A63F → #B4472A` on active.
Word files: Carlito, Caladea and Liberation stand in for Calibri, Cambria, Arial, Times New Roman and Courier New. Their letters are just as wide, so lines and pages stay where they were.

## The cat
Drawn by `branding/make_margay.py`; `branding/make_assets.py` puts everything in its place. It has moods: awake (logo, `fastfetch`),
asleep (lock screen, while the wallpaper is one of ours), looking (an update starts), happy (the update worked completely; never after a
failure), curious ("updates are ready"), worried (battery, full disk, old backup). In the bar it is a glyph of our own font (`MargayMoods.otf`), chosen by
`margay-mood`.

## Repo layout
See [README.md](README.md). `packages/margay-system/root/` is laid over every system and updated as a package;
`archiso/` holds only the live USB and the installer; `tools/` builds and tests, `branding/` holds artwork.

Distro identifiers: `ID=margay`, `ID_LIKE=arch`, `NAME="MargayOS"`, hostname default `margay`, live user `margay` (no password, autologin; created at boot on the live ISO only, never in the image).
