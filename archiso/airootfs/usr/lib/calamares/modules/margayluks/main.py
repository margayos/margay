#!/usr/bin/env python3
"""Calamares job: passwords that can be typed the same way everywhere, before and after the desktop starts.

Login screen: it gets the keyboard layout chosen in the installer (see console_keys).

Disk password: GRUB asks for it. cryptsetup's own settings (1 GB of memory, 4 threads) take GRUB 5-8 s and may
not fit on small computers, so the key is made again with 256 MB (128 MB on slow ones): 1-3 s.
GRUB also only knows the US keyboard. For other layouts a second key is added: the text the same key presses
give on a US keyboard, so the password can be typed the way it was chosen.
"""
import ctypes as C
import gzip
import os
import re
import subprocess
import time

import libcalamares
from libcalamares.utils import debug, warning


def pretty_name():
    return "Set up the keyboard and the disk password"


def cryptsetup(*args, secret=None):
    r = subprocess.run(["cryptsetup", "-q", *args], input=secret, capture_output=True, timeout=300)
    if r.returncode:
        warning(f"margayluks: cryptsetup {args[0]}: {r.stderr.decode(errors='replace').strip()}")
    return r.returncode == 0


def console_keys(root):
    """Give the text screen, where people log in, exactly the keyboard the desktop has.

    The ready-made console tables differ from it or do not exist: "de" types a backslash with the ß key, so a password
    chosen in the installer could not be typed at the login screen. A second layout (us and ru) also works the same way
    there: Alt+Shift switches.
    """
    with open(root + "/etc/X11/xorg.conf.d/00-keyboard.conf") as f:
        chosen = dict(re.findall(r'Option\s+"Xkb(\w+)"\s+"([^"]*)"', f.read()))
    layout, variant, options = (chosen.get(k, "") for k in ("Layout", "Variant", "Options"))
    if layout in ("", "us") and not variant:
        return
    made = subprocess.run(["ckbcomp", "-model", "pc105", "-layout", layout, "-variant", variant, "-option", options],
                          capture_output=True, timeout=60)
    if made.returncode or b"U+0061" not in made.stdout:  # no Latin letters: the login name could not be typed
        warning(f"margayluks: no console table from {layout} {variant}: {made.stderr.decode(errors='replace').strip()[:200]}")
        return
    table = root + "/usr/share/kbd/keymaps/margay.map.gz"
    with gzip.open(table, "wb") as f:
        f.write(made.stdout)
    if subprocess.run(["loadkeys", "--parse", "--unicode", table], capture_output=True, timeout=60).returncode:
        warning("margayluks: loadkeys does not understand the console table")
        os.remove(table)
        return
    conf = root + "/etc/vconsole.conf"
    with open(conf) as f:
        lines = [line.rstrip("\n") for line in f if not line.startswith("KEYMAP=")]
    with open(conf, "w") as f:
        f.write("\n".join(lines + ["KEYMAP=margay"]) + "\n")


def us_typing(text, layout, variant):
    """What a US keyboard would have produced for the same keys, or None if a key has no plain equivalent."""
    class Names(C.Structure):
        _fields_ = [(n, C.c_char_p) for n in ("rules", "model", "layout", "variant", "options")]
    x = C.CDLL("libxkbcommon.so.0")
    x.xkb_context_new.restype = x.xkb_keymap_new_from_names.restype = C.c_void_p
    x.xkb_keymap_new_from_names.argtypes = [C.c_void_p, C.POINTER(Names), C.c_int]
    x.xkb_keymap_key_get_syms_by_level.argtypes = [C.c_void_p, C.c_uint32, C.c_uint32, C.c_uint32, C.POINTER(C.POINTER(C.c_uint32))]
    x.xkb_keysym_to_utf32.argtypes = [C.c_uint32]
    x.xkb_keysym_to_utf32.restype = C.c_uint32
    context = x.xkb_context_new(0)

    def keys(lay, var):
        keymap = x.xkb_keymap_new_from_names(context, C.byref(Names(None, None, lay.encode(), var.encode(), None)), 0)
        table = {}
        for code in [*range(10, 22), *range(24, 36), *range(38, 50), 51, *range(52, 62), 65, 94]:
            for level in (0, 1):
                syms = C.POINTER(C.c_uint32)()
                if x.xkb_keymap_key_get_syms_by_level(keymap, code, 0, level, C.byref(syms)) == 1:
                    char = x.xkb_keysym_to_utf32(syms[0])
                    if char:
                        table[(code, level)] = chr(char)
        return table

    where = {}
    for key, char in keys(layout, variant).items():
        where.setdefault(char, key)
    us = keys("us", "")
    out = [us.get(where.get(c)) for c in text]
    return None if None in out else "".join(out)


def run():
    gs = libcalamares.globalstorage
    root = gs.value("rootMountPoint")
    try:
        console_keys(root)
    except Exception as e:
        warning(f"margayluks: {e!r}")
    done = set()
    for part in gs.value("partitions") or []:
        password, device = part.get("luksPassphrase"), part.get("device")
        if not password or not device or device in done:
            continue
        done.add(device)
        dump = subprocess.run(["cryptsetup", "luksDump", device], capture_output=True, text=True).stdout
        if not re.search(r"Version:\s+2", dump):
            debug(f"margayluks: {device} is not LUKS2")
            continue
        secret = password.encode()
        kdf = ["--pbkdf", "argon2id", "--pbkdf-force-iterations", "4", "--pbkdf-parallel", "1", "--pbkdf-memory"]
        started = time.monotonic()
        cryptsetup("luksConvertKey", *kdf, "262144", "--key-slot", "0", "--key-file", "-", device, secret=secret)
        memory = "262144"
        if time.monotonic() - started > 6:  # old computer: GRUB would need more than 5 s
            memory = "131072"
            cryptsetup("luksConvertKey", *kdf, memory, "--key-slot", "0", "--key-file", "-", device, secret=secret)
        # the key file is 2048 random bytes: slow hashing adds nothing but waiting at every start
        cryptsetup("luksConvertKey", "--pbkdf", "pbkdf2", "--pbkdf-force-iterations", "1000", "--key-slot", "1",
                   "--key-file", root + "/crypto_keyfile.bin", device)
        cryptsetup("config", "--priority", "prefer", "--key-slot", "1", device)
        # let the SSD know about freed space, or it gets slow over time. Settings can turn it off (margay-admin trim)
        cryptsetup("refresh", "--allow-discards", "--persistent", "--key-file", root + "/crypto_keyfile.bin", part.get("luksMapperName") or "")
        layout, variant = gs.value("keyboardLayout") or "us", gs.value("keyboardVariant") or ""
        if layout != "us" or variant:
            try:
                typed = us_typing(password, layout, variant)
            except Exception as e:
                warning(f"margayluks: {e!r}")
                typed = None
            if typed and typed != password:
                cryptsetup("luksAddKey", *kdf, memory, "--key-file", root + "/crypto_keyfile.bin", device, "-", secret=typed.encode())
            elif typed is None:
                gs.insert("margayTypeUS", True)
