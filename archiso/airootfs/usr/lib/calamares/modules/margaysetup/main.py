#!/usr/bin/env python3
"""Calamares job: write what was picked on the Desktop, Colour, Kernel, Privacy and Users pages into the new system.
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

    # your own setup from a USB stick, if you chose one (margay-install-setup). Broken parts are ignored when it is used
    try:
        with open("/run/margay-setup.margay") as f:
            setup = json.load(f)
    except (OSError, ValueError, RecursionError):
        setup = {}
    part = lambda name, kind: setup[name] if isinstance(setup.get(name), kind) else kind()

    desktop, colour = pick("desktop", "auto"), pick("colour", "ochre")
    if colour == "own":
        colour = "#" + str(part("look", dict).get("accent_hex"))
    write("/etc/margay/session", desktop + "\n")
    write("/etc/margay/look.json", json.dumps({"accent": colour, "mode": "dark"}) + "\n")
    if pick("kernel", "safer") == "faster":
        path = root + "/etc/default/grub"
        with open(path) as f:
            text = f.read()
        with open(path, "w") as f:
            f.write(re.sub(r"(?m)^GRUB_TOP_LEVEL=.*", 'GRUB_TOP_LEVEL="/boot/vmlinuz-linux-zen"', text))

    answers = gs.value("margayform_privacy") or {}
    todo = [(what, answers[what]) for what, usual in (("dns", "quad9"), ("mac", "stable")) if answers.get(what, usual) != usual]
    todo += [("only-encrypted", "off")] * (answers.get("only-encrypted") is False) + [("lite", "on")] * (answers.get("lite") is True)
    lid = part("system", dict).get("lid")
    if isinstance(lid, list) and len(lid) == 2 and all(x in ("suspend", "lock", "poweroff", "ignore") for x in lid) and set(lid) != {"suspend"}:
        todo.append(("lid", *lid))
    for what in todo:
        if target_env_call(["env", "MARGAY_INSTALLING=1", "/usr/local/bin/margay-admin", *what]):
            warning(f"margaysetup: {' '.join(what)} did not work")
    if answers.get("firewall") is False:
        path = root + "/etc/ufw/ufw.conf"
        with open(path) as f:
            text = f.read()
        with open(path, "w") as f:
            f.write(re.sub(r"(?m)^ENABLED=.*", "ENABLED=no", text))
    # What belongs to the user's own settings is put there at the first login (margay-setup first-login).
    # What was picked on the pages counts, not what the file says
    lock, usb = str(answers.get("lock", "10")), answers.get("usb-lock") is not False
    if setup or lock != "10" or not usb:
        setup["system"] = {**part("system", dict), "lock": int(lock)}
        setup["switches"] = [s for s in part("switches", list) if s != "no-usb-lock"] + ["no-usb-lock"] * (not usb)
        if (setup.get("session") == "easy") != (desktop == "easy"):
            setup["session"] = desktop
        write("/etc/margay/setup.margay", json.dumps({"margay-setup": 1, **setup}, ensure_ascii=False) + "\n")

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
