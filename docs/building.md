# Building and testing MargayOS

## Build

You need about 15 GB of free space, KVM for testing, and an extracted
[Arch bootstrap](https://archlinux.org/download/) in `../root.x86_64`. Building needs root for the chroot; for now the
scripts read your sudo password from a file. Make that file readable only by you, keep it outside this folder, and
delete it afterwards.

```sh
./build.sh <password-file>                         # the finished ISO lands in ../out
tools/chroot-run.sh <password-file> env MARGAY_ZSTD=3 bash /margay/tools/make-iso.sh   # quick test build
tools/chroot-run.sh <password-file> bash /margay/tools/check-packages.sh               # package names and size
tools/release.sh <password-file>                   # only our own packages: an update for installed systems
```

The first build makes `keys/`. It must never be published. Keep an encrypted copy somewhere else:

- `iso.key` signs the ISO's boot files for Secure Boot. With a new key, everyone has to enroll again.
- `gnupg/` signs the packages. Without it, installed systems can never get another MargayOS update.

## Where things are

- `packages/margay-system/root/`: everything an installed MargayOS adds to Arch. A change here reaches users as an update.
  `busy.c` next to it is a small add-on that keeps GTK 3 programs from crashing when a busy drive is ejected.
- `archiso/`: the live USB and the installer.
- `tools/`: building and testing. `branding/`: artwork. `docs/site/`: the website.

[SPEC.md](../SPEC.md) has the design decisions and limits.

## Updates for installed systems

Arch's updates work without us. For our own fixes there is a signed package repository:

1. Raise `pkgver` in `packages/margay-system/PKGBUILD`, run `tools/release.sh <password-file>`, try the result.
2. The first time: put the download address in `release.conf`.
3. `tools/release.sh <password-file> --publish ORGANISATION/REPOSITORY` uploads it and checks every file.

If our server is down, `margay-update` still installs Arch's updates. Users can switch the channel off in
*Settings > Updates and undo*.

## The list of optional apps

Edit `archiso/airootfs/etc/calamares/modules/apps.conf`, then run `tools/app-sizes.py`. It fills in the sizes and checks
that every app still exists. Run it before each release, then rebuild the website, which shows the new sizes. If the number of apps changes, update it in `README.md` and `docs/install.md` too.

## The website

`python3 branding/site/make_site.py` writes the pages into `docs/site/`. It needs nothing but Python, and stops if a link
leads nowhere. Its parts:

- `branding/site/parts/`: the header, footer and page head that every page shares. `branding/site/pages/`: one file per page.
- `docs/site/site.css` and `page.js`: the shared look and movement, edited in place. Run the script afterwards: the pages
  name the version they need.
- `docs/site/art/`: the painted cat of the home page in several sizes. `page.js` picks the one that fits the visitor's
  screen. `python3 branding/site/make_spots.py` makes them again when `branding/margay-b.jpg` changes (it needs NumPy,
  SciPy and Pillow).
- *Install* and *Using it* are made from `docs/install.md` and `docs/using.md`, *Releases* from `CHANGELOG.md`, the
  shortcuts and the app list from the system's own files. Change those, then run the script.
- Screenshots: `python3 branding/site/add_shots.py <folder with PNG files>` brings them in (it needs Pillow). Describe each
  one in `branding/site/shots.json`, then run `make_site.py`. The home page shows them once there is at least one.
- `branding/site/download.json`: fill it in for a release (`version`, `size`, `url`, `checksums`), and the Download page
  shows the button instead of "Not yet".

## Test in a VM

```sh
tools/vm.sh demo --iso margayos-<date>-x86_64.iso --disk demo.img --fw uefi   # or bios, sb; --gpu gl for Hyprland
tools/vmctl.py demo wait 40 shot desktop          # screenshot in ../out/vm/demo/desktop.png
tools/vmctl.py demo quit
```

`tools/mock-windows.sh` makes Windows-like disks, to test installing next to Windows.
