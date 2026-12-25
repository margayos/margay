#!/usr/bin/env bash
# Build the MargayOS ISO from any distro.
#   ./build.sh <sudo-password-file> [--resume]
set -euo pipefail
cd "$(dirname "$0")"
PW="$1"; shift
tools/chroot-run.sh "$PW" /margay/tools/build-aur.sh
tools/chroot-run.sh "$PW" /margay/tools/build-packages.sh
exec tools/chroot-run.sh "$PW" /margay/tools/make-iso.sh "$@"
