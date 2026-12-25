#!/usr/bin/env python3
"""Calamares job: write what was picked on the Desktop, Colour, Kernel and Users pages into the new system.
Everything here can be changed later in Settings."""
import json
import os
import re
import shutil

import libcalamares
from libcalamares.utils import target_env_call, warning


def pretty_name():
    return "Apply your choices"


def run():
    gs = libcalamares.globalstorage
    root = gs.value("rootMountPoint")

    def write(path, text, mode=0o644):
        os.makedirs(os.path.dirname(root + path), exist_ok=True)
        with open(root + path, "w") as f:
            f.write(text)
        os.chmod(root + path, mode)

    def pick(page, default):
        return gs.value("packagechooser_" + page) or default

    write("/etc/margay/session", pick("desktop", "auto") + "\n")
    write("/etc/margay/look.json", json.dumps({"accent": pick("colour", "ochre"), "mode": "dark"}) + "\n")
    if pick("kernel", "safer") == "faster":
        path = root + "/etc/default/grub"
        with open(path) as f:
            text = f.read()
        with open(path, "w") as f:
            f.write(re.sub(r"(?m)^GRUB_TOP_LEVEL=.*", 'GRUB_TOP_LEVEL="/boot/vmlinuz-linux-zen"', text))

    user = gs.value("username")
    if not user:
        return
    # the login screen starts with the user name filled in
    write("/var/cache/tuigreet/lastuser", user)
    target_env_call(["chown", "-R", "greeter:greeter", "/var/cache/tuigreet"])
    if gs.value("autoLoginUser") or gs.value("autologinUser"):
        with open(root + "/etc/greetd/config.toml", "a") as f:
            f.write(f'\n[initial_session]\ncommand = "/usr/local/bin/margay-session"\nuser = "{user}"\n')
        encrypted = any(p.get("luksMapperName") for p in gs.value("partitions") or [])
        if encrypted:
            # Nobody types the login password, so nothing could open the password store of the apps.
            # The disk is encrypted already: give the store no password of its own.
            home = f"/home/{user}/.local/share/keyrings"
            write(home + "/Default_keyring.keyring", "[keyring]\ndisplay-name=Default keyring\nctime=0\nmtime=0\nlock-on-idle=false\nlock-after=false\n", 0o600)
            write(home + "/default", "Default_keyring", 0o600)
            target_env_call(["chown", "-R", f"{user}:{user}", f"/home/{user}/.local"])
            os.chmod(root + home, 0o700)
