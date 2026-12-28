#!/usr/bin/env bash
# Build the MargayOS ISO on any distro that has podman, git and openssl. Needs no sudo: everything happens in a closed box, see tools/box.sh.
# It builds what is committed. The finished ISO lands in ../out
#   ./build.sh [--resume]
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -f keys/iso.key ]]; then # signs the ISO's boot files for Secure Boot. The private half stays on this computer
    umask 077; mkdir -p keys
    openssl req -newkey rsa:2048 -nodes -new -x509 -sha256 -days 7300 -subj "/CN=MargayOS ISO Signing Key/" -keyout keys/iso.key -out keys/iso.crt
    openssl x509 -outform DER -in keys/iso.crt -out keys/iso.cer
fi
tools/box.sh bash /margay/tools/build-aur.sh
tools/box.sh bash /margay/tools/build-packages.sh
export KEY=1
exec tools/box.sh bash /margay/tools/make-iso.sh "$@"
