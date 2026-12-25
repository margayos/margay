#!/usr/bin/env python3
"""Calamares job: install the apps ticked on the "Apps" page into the new system.

Apps, packages and Flathub IDs come from apps.conf. Nothing here may stop the installation: whatever
can't be installed is written to NOT_INSTALLED, which margay-welcome shows at the first login.
"""
import os
import re
import shutil

import libcalamares
from libcalamares.utils import debug, target_env_process_output, warning

CONF = "/etc/calamares/modules/apps.conf"
LOG = "/var/log/margay-install.log"
NOT_INSTALLED = "/var/lib/margay/apps-not-installed.txt"
HOUR = 3600
SPARE_MB = 2500  # kept free for the update that comes first, and for the user

status = "Installing extra apps"


def pretty_name():
    return "Install extra apps"


def pretty_status_message():
    return status


def say(message, progress=None):
    global status
    status = message
    log(f"apps: {message}\n")
    if progress is not None:
        libcalamares.job.setprogress(progress)


def root():
    return libcalamares.globalstorage.value("rootMountPoint")


def log(text):
    try:
        with open(root() + LOG, "a") as f:
            f.write(text if text.endswith("\n") else text + "\n")
    except OSError as e:
        debug(f"apps: no log: {e}")


def in_target(*command, timeout=HOUR // 6):
    """Run a command in the new system. True if it worked."""
    log("+ " + " ".join(command) + "\n")
    try:
        target_env_process_output(list(command), log, "", timeout)
        return True
    except Exception as e:  # failed, or took longer than the timeout
        warning(f"apps: {command[0]} failed: {e}")
        log(f"failed: {e}\n")
        if command[0] == "pacman":
            # a pacman that was killed leaves its lock behind; nothing else uses the new system now
            try:
                os.unlink(root() + "/var/lib/pacman/db.lck")
            except FileNotFoundError:
                pass
        return False


def free_mb():
    return shutil.disk_usage(root()).free // 10**6


def chosen(conf):
    names = set()
    for operation in libcalamares.globalstorage.value("packageOperations") or []:
        if operation.get("source") == "netinstall@apps":
            for key in ("install", "try_install"):
                names.update(operation.get(key) or [])
    return [a for g in conf["groups"] for a in g["packages"] if a["name"] in names]


def unticked(conf, apps):
    """Included parts the user doesn't want. What a chosen coding tool needs stays."""
    keep = {p for a in apps for p in a.get("pacman", [])}
    if any("user-tool" in a for a in apps):
        keep |= {"nodejs", "npm", "uv"}
    return [p for g in conf["groups"] for a in g["packages"] if a.get("included") and a not in apps
            for p in a["pacman"] if p not in keep]


def remove(packages):
    say("Leaving out the parts you unticked", 0.01)
    here = [p for p in packages if in_target("pacman", "-Qq", p)]
    if here and not in_target("pacman", "-Rns", "--noconfirm", *here):
        for p in here:
            in_target("pacman", "-Rns", "--noconfirm", p)


def open_ports(ports):
    # While ufw counts as switched off it only writes the rule down and leaves the installer's own
    # firewall alone.
    path = root() + "/etc/ufw/ufw.conf"
    with open(path) as f:
        before = f.read()
    try:
        with open(path, "w") as f:
            f.write(re.sub(r"(?m)^ENABLED=.*", "ENABLED=no", before))
        for port in ports:
            in_target("ufw", "allow", str(port))
    finally:
        with open(path, "w") as f:
            f.write(before)


def after_install(app):
    for unit in app.get("enable", []):
        in_target("systemctl", "enable", unit)
    for unit in app.get("enable-user", []):
        in_target("systemctl", "--global", "enable", unit)
    if app.get("ports"):
        open_ports(app["ports"])


def by_hand(app):
    return f"margay-app add \"{app['name']}\""


def install(conf, apps):
    """Returns [(app, why it was not installed)]."""
    skipped, fits = [], []
    room = free_mb() - SPARE_MB
    runtimes = set()
    for app in apps:
        need = int(app.get("size", 0) * 1.4)  # the download sits next to the installed files for a while
        if app.get("runtime") not in runtimes | {None}:
            need += conf["runtimes"].get(app["runtime"], 0)
        if need > room:
            skipped.append((app, "not enough disk space"))
            continue
        room -= need
        runtimes.add(app.get("runtime"))
        fits.append(app)

    from_arch = [a for a in fits if "pacman" in a]
    from_flathub = [a for a in fits if "flatpak" in a]
    done = 0

    def install_arch(some):
        return in_target("pacman", "-S", "--noconfirm", "--needed", *[p for a in some for p in a["pacman"]], timeout=3 * HOUR)

    if from_arch:
        say("Updating the system before adding apps", 0.02)
        # Everything first: a new app on an older image's libraries may not start
        if (in_target("pacman", "-Sy", "--noconfirm", "--needed", "archlinux-keyring")
                and in_target("pacman", "-Su", "--noconfirm", timeout=3 * HOUR)):
            say("Downloading and installing " + ", ".join(a["name"] for a in from_arch), 0.1)
            together = install_arch(from_arch)
            for app in from_arch:
                if not together:  # one of them is the problem: go one by one
                    say(f"Installing {app['name']}", 0.1 + 0.9 * done / len(fits))
                if together or install_arch([app]):
                    after_install(app)
                else:
                    skipped.append((app, "download or installation failed"))
                done += 1
        else:
            skipped += [(a, "no connection to the Arch repositories") for a in from_arch]
            done = len(from_arch)
        cache = root() + "/var/cache/pacman/pkg"
        for name in os.listdir(cache):
            if ".pkg.tar" in name:
                os.unlink(os.path.join(cache, name))

    for app in from_flathub:
        say(f"Downloading and installing {app['name']} from Flathub", 0.1 + 0.9 * done / len(fits))
        if in_target("flatpak", "install", "--system", "--noninteractive", "flathub", app["flatpak"], timeout=2 * HOUR):
            after_install(app)
        else:
            skipped.append((app, "download or installation failed"))
        done += 1
    return skipped


def report(skipped):
    path = root() + NOT_INSTALLED
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write("These apps could not be added while installing.\n"
                "To add one now: open a terminal (SUPER + Return)\n"
                "and paste the line below its name. Press q to close this.\n")
        for app, why in skipped:
            f.write(f"\n{app['name']}: {why}\n    {by_hand(app)}\n")


def run():
    conf = libcalamares.utils.load_yaml(CONF)
    apps = chosen(conf)
    gone = unticked(conf, apps)
    if gone:
        remove(gone)
    tools = [a["user-tool"] for a in apps if "user-tool" in a]
    if tools:  # they live in the user's own folder: margay-welcome installs them at the first login
        os.makedirs(root() + "/etc/margay", exist_ok=True)
        with open(root() + "/etc/margay/user-tools", "w") as f:
            f.write("\n".join(tools) + "\n")
    apps = [a for a in apps if not a.get("included") and "user-tool" not in a]
    if not apps:
        return
    say("Chosen: " + ", ".join(a["name"] for a in apps), 0.01)
    try:
        skipped = install(conf, apps)
    except Exception as e:
        warning(f"apps: {e!r}")
        log(f"apps: stopped: {e!r}\n")
        skipped = [(a, "the installer had a problem") for a in apps]
    if skipped:
        report(skipped)
    say(f"{len(apps) - len(skipped)} of {len(apps)} apps installed", 1.0)
