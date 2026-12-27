#!/bin/bash
# Runs INSIDE the Arch chroot as root: build the packages of MargayOS itself and sign the whole [margay] repository.
# /home/builder/repo is what the ISO is built from; /out/repo is the part that installed systems download.
set -euo pipefail
. /margay/release.conf
K=/margay/keys/gnupg
export GNUPGHOME=$K
if [[ ! -d $K ]]; then
    echo "Making the package signing key. Back up the keys folder: without it installed systems can never be updated again."
    install -d -m 0700 "$K"; gpg --batch --passphrase '' --quick-gen-key "MargayOS package signing" ed25519 sign never
fi
fpr=$(gpg --batch --with-colons --list-secret-keys | awk -F: '/^fpr/{print $10; exit}'); [[ $fpr =~ ^[0-9A-F]{40}$ ]]
gpg --batch --export "$fpr" > /tmp/margay.gpg
P=/margay/packages/margay-keyring
if ! cmp -s /tmp/margay.gpg $P/margay.gpg; then cp /tmp/margay.gpg $P/margay.gpg; echo "$fpr:4:" > $P/margay-trusted; : > $P/margay-revoked; fi
need=(gtk3 thunar wayland wayland-protocols libpipewire libseccomp) # for the helpers and add-ons in margay-system
pacman -Q "${need[@]}" > /dev/null 2>&1 || pacman -Sy --noconfirm --needed "${need[@]}" > /dev/null
rm -rf /home/builder/own
rm -f /home/builder/repo/margay-keyring-[0-9]* /home/builder/repo/margay-system-[0-9]* /home/builder/repo/margay.db* /home/builder/repo/margay.files*
mkdir -p /home/builder/repo; cp -r /margay/packages /home/builder/own; chown -R builder: /home/builder/own /home/builder/repo
for p in margay-keyring margay-system; do # -d: they only need each other
    su builder -c "cd ~/own/$p && MARGAY_CHANNEL='$MARGAY_CHANNEL' PKGDEST=/home/builder/repo PKGEXT=.pkg.tar.zst makepkg -df --noconfirm"
done
cd /home/builder/repo; chown -R root: .
for f in *.pkg.tar.zst; do gpg --batch --verify "$f.sig" "$f" 2>/dev/null || gpg --batch --yes --detach-sign "$f"; done # also after a new key
repo-add -q --sign margay.db.tar.gz ./*.pkg.tar.zst
# for installed systems: no installer packages; real files, because web hosts don't keep links
rm -rf /out/repo
mkdir /out/repo; cp margay-{system,keyring}-[0-9]*.zst* shim-signed-*.zst* bibata-*.zst* ckbcomp-*.zst* /out/repo/
cd /out/repo; repo-add -q --sign margay.db.tar.gz ./*.pkg.tar.zst
for f in db files; do mv -f margay.$f.tar.gz margay.$f; mv -f margay.$f.tar.gz.sig margay.$f.sig; done
chmod -R a+rX /out/repo; ls -la; echo PACKAGES_OK
