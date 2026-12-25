#!/usr/bin/env bash
# Bring out an update for installed systems.
#   tools/release.sh <sudo-password-file>                  build and sign into out/repo; nothing leaves this computer
#   tools/release.sh <sudo-password-file> --publish O/R    then upload it to the GitHub repository O/R (release "packages")
# Raise pkgver in packages/margay-system/PKGBUILD first, or nobody sees the update.
set -euo pipefail
cd "$(dirname "$0")/.."
tools/chroot-run.sh "$1" /margay/tools/build-packages.sh
[[ ${2:-} == --publish ]] || { echo "Ready in out/repo. Nothing was uploaded."; exit 0; }
r=$3; [[ $r =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] || { echo "Give the repository as organisation/name"; exit 2; }
url="https://github.com/$r/releases/download/packages"
grep -qx "MARGAY_CHANNEL=$url" release.conf || { echo "First set MARGAY_CHANNEL=$url in release.conf, then run this again."; exit 1; }
gh release view packages -R "$r" >/dev/null 2>&1 || gh release create packages -R "$r" --latest=false --title "Packages" --notes "Updates for installed systems. Every file is signed."
cd ../out/repo
# packages first and the list last, so a computer that updates right now never sees a list with missing files
gh release upload packages -R "$r" --clobber -- *.pkg.tar.zst *.pkg.tar.zst.sig
gh release upload packages -R "$r" --clobber -- margay.{files,db}{,.sig}
for f in *; do [[ $(curl -sL "$url/$f" | sha256sum) == "$(sha256sum < "$f")" ]] || { echo "PROBLEM: $f differs online"; exit 1; }; done
echo "Published and checked: $url"
