# Building and testing MargayOS

## Build

You need [podman](https://podman.io), git, about 25 GB of free space, and KVM for testing. Any distro will do. Everything happens
in a closed box, a small Arch Linux in `../root.x86_64` that podman runs without root. So nothing asks for `sudo`, and the box
sees nothing of your computer but a copy of what is committed here, the scratch folder `../work` and the finished ISOs.

```sh
./build.sh                                                       # the finished ISO lands in ../out
MARGAY_ZSTD=3 KEY=1 tools/box.sh bash /margay/tools/make-iso.sh   # quick test build, once build.sh has run
tools/box.sh bash /margay/tools/check-packages.sh                # package names and size
podman unshare rm -rf ../root.x86_64 ../work                     # throw the box away; the next build makes a new one
```

The first build makes `keys/iso.key`, which signs the ISO's boot files for Secure Boot. With a new key, everyone has to enroll
again. The folder `keys/` must never be published. Keep an encrypted copy somewhere else.

## Where things are

- `packages/margay-system/root/`: everything an installed MargayOS adds to Arch. A change here reaches users as an update.
  `busy.c` next to it is a small add-on that keeps GTK 3 programs from crashing when a busy drive is ejected.
- `archiso/`: the live USB and the installer.
- `tools/`: building and testing. `branding/`: artwork. `docs/site/`: the website.

[SPEC.md](../SPEC.md) has the design decisions and limits.

## Updates for installed systems

Arch's updates come from Arch, with or without us. Everything in `packages/` comes from two public GitHub repositories:
`margayos/packages-test` for people who chose *Test versions* in *Settings > Updates and undo*, and `margayos/packages` for
everybody else. Each update is a release there. It appears in one go, and afterwards nobody can change its files, not even we.

1. Raise `pkgrel` or `pkgver` in the `PKGBUILD` of every package you changed, and commit. Without that, nobody gets it.
2. `tools/release.sh build` builds what is committed and signs it. It asks for the password of the signing key. The build runs
   in a box without your files, the keys or the internet, and needs no sudo.
3. `tools/release.sh test` puts it online for the test channel. Run `margay-update` on a computer that uses it, and try it.
4. `tools/release.sh stable` gives everybody exactly the same files.

**An update is bad?** `tools/release.sh back stable` offers the one before it again. Computers that already have the bad one
keep it until something newer comes, so bring out a repaired one soon.

GitHub's address needs about two minutes until it leads to a new update, or back to the one before. The tool waits for that.

**Once a month:** `tools/release.sh status` says what is online, and whether there is something newer of the three packages we
take from others: shim (Secure Boot), the cursor theme and ckbcomp. Then change the version and checksum in their `PKGBUILD`.

If GitHub is down, or something there is broken or not signed by us, `margay-update` says so and installs Arch's updates only.

### The keys

`tools/keys.sh new <folder>` makes two keys, and every MargayOS trusts both. The signing key stays in `keys/gnupg` and only
opens with its password. The spare is written to `<folder>`, a USB stick, and is never kept on the computer. Copy its text into
a password manager as well. `tools/keys.sh check <file>` tells whether a spare still works; try that once a year.

### Whose name is on an update

GitHub shows for good who brought out a release. So that is nobody's own account, but a small helper of the organisation: a
*GitHub App* called *MargayOS updates*. Its key is `keys/github-app.pem`, and its *client ID* is in `keys/github-app.id`.
It needs the rights *Contents: read and write* and *Administration: read-only*, no webhook, and must be installed in the two
update repositories and nowhere else.

Is its key lost or stolen? The app's page (*organization > Settings > Developer settings > GitHub Apps*) makes a new one and
deletes the old one. Somebody who has it can put files online, but no MargayOS accepts them without the signing key.

### If the signing key is lost or stolen

1. `tools/keys.sh use-spare <spare file> <folder>`: the spare becomes the signing key, the old key is blocked, and a new spare
   goes into the folder.
2. Commit `packages/margay-keyring` and bring out an update. Computers get the new keys with it, also those that missed some
   updates, because they knew the spare from the start. Only a computer that misses two changes of keys in a row can't follow.
3. Keep the new spare where the old one was, and destroy the old one.

Without the signing key and without the spare, installed systems can't get another MargayOS update by themselves. Arch's updates
go on.

### Moving to another address

The addresses are in `packages/margay-system/root/usr/share/margay/channel`. Any web server will do, but `tools/release.sh` only
uploads to GitHub releases. A new repository there needs one commit, *Settings > General > Releases > Enable release
immutability*, and the helper. For another owner, make a new helper.

1. Change the addresses, raise the version, commit, and bring the update out at the new address.
2. Bring out the same update at the old addresses too. Every computer that gets it uses the new address from then on:
   `MARGAY_TO=<owner>/<old test repository> tools/release.sh test`, then
   `MARGAY_TO=<owner>/<old repository> tools/release.sh stable`. An old address of another owner needs their helper:
   set `MARGAY_KEYS` to a folder with its two files.
3. Leave the old address online for as long as you can.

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

`tools/mock-windows.sh demo.img gpt plain` makes a Windows-like disk, to test installing next to Windows, and
`tools/mock-windows.sh demo.img check` tells afterwards whether "Windows" is unharmed. The part that needs root runs in a throwaway
machine started from the ISO: `tools/vm-root.sh`.
