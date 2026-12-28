#!/usr/bin/env bash
# The QEMU of the build box, started on this computer with its own libraries. Needs no root, only access to /dev/kvm. For vm.sh and vm-root.sh.
R="$(cd "$(dirname "$0")/../.." && pwd)/root.x86_64"; Q="$R/usr/lib"
[[ -e $R/usr/bin/qemu-system-x86_64 ]] || { echo "No QEMU yet: run ./build.sh first"; exit 1; }
export __EGL_VENDOR_LIBRARY_DIRS="$R/usr/share/glvnd/egl_vendor.d" GBM_BACKENDS_PATH="$Q/gbm" LIBGL_DRIVERS_PATH="$Q/dri" QEMU_MODULE_DIR="$Q/qemu"
exec "$Q/ld-linux-x86-64.so.2" --library-path "$Q:$Q/pulseaudio" "$R/usr/bin/qemu-system-x86_64" -L "$R/usr/share/qemu" "$@"
