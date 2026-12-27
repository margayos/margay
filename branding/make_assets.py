#!/usr/bin/env python3
"""Draw all Margay artwork (make_margay.py) and the installer's preview pictures, and put them in their places.
Run again any time:  python3 branding/make_assets.py"""
import shutil
from pathlib import Path

from PIL import Image, ImageDraw

import make_margay as art

HERE = Path(__file__).resolve().parent; ROOT = HERE.parent; OUT = art.OUT
SYSTEM = ROOT / "packages/margay-system/root"
INSTALLER = ROOT / "archiso/airootfs/usr/share/calamares/branding/margay"
GRUB = SYSTEM / "usr/share/grub/themes/margay"
BG, SURFACE, OVERLAY, FAINT, TEXT = "#0E0D0C", "#1E1713", "#33281F", "#8A7A63", "#F3E6CF"
look = {}; exec((SYSTEM / "usr/local/bin/margay-look").read_text().split("GNOME = ")[0].split("import Path\n")[1].replace("HOME = Path.home()", "HOME = Path()"), {"Path": Path}, look)
ACCENTS = look["ACCENTS"]


def put(name, dest):
    dest = Path(dest); dest.parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(OUT / name, dest)


def jpg(name, dest, size=None, quality=88):
    """A tenth of the size of the PNG. GRUB can only read the plain (not progressive) kind."""
    im = Image.open(OUT / name).convert("RGB")
    if size: im = im.resize(size, Image.LANCZOS)
    im.save(dest, "JPEG", quality=quality, optimize=True, progressive=False)


# ---------- previews for the installer pages, drawn at twice their size ----------
W, H = 960, 540


def window(d, x, y, w, h, accent, title=False, lines=5, active=True):
    d.rounded_rectangle((x, y, x + w, y + h), 14, fill=BG, outline=accent if active else OVERLAY, width=4)
    if title:
        d.rounded_rectangle((x + 4, y + 4, x + w - 4, y + 34), 11, fill=SURFACE); d.rectangle((x + 4, y + 22, x + w - 4, y + 34), fill=SURFACE)
        for i, c in enumerate((FAINT, FAINT, "#FF6154")): d.ellipse((x + w - 82 + i * 24, y + 12, x + w - 70 + i * 24, y + 24), fill=c)
        d.rounded_rectangle((x + 18, y + 15, x + 110, y + 22), 3, fill=FAINT)
    top = y + (52 if title else 26)
    for i in range(min(lines, (h - 24 - top + y) // 24 + 1)):
        width = (.55, .75, .4, .66, .5, .7, .35)[i % 7]
        d.rounded_rectangle((x + 22, top + i * 24, x + 22 + int((w - 60) * width), top + 8 + i * 24), 4, fill=accent if i % 3 == 0 else FAINT)


def bar(im, d, accent, bottom=False):
    y = H - 44 if bottom else 0; d.rectangle((0, y, W, y + (44 if bottom else 34)), fill=SURFACE)
    cat = art.mark(30 if bottom else 26, accent, small=True); im.paste(cat, (12, y + (7 if bottom else 4)), cat)
    if bottom:
        for i in range(3):
            d.rounded_rectangle((58 + i * 140, y + 8, 184 + i * 140, y + 36), 10, fill=OVERLAY if i == 1 else SURFACE)
            d.rounded_rectangle((90 + i * 140, y + 18, 160 + i * 140, y + 26), 4, fill=TEXT if i == 1 else FAINT)
    else:
        d.rounded_rectangle((52, 6, 92, 28), 10, fill=accent)
        for i in range(2): d.ellipse((108 + i * 26, 13, 116 + i * 26, 21), fill=FAINT)
    for i in range(5): d.rounded_rectangle((W - 60 - i * 46, y + (18 if bottom else 13), W - 28 - i * 46, y + (26 if bottom else 21)), 4, fill=FAINT)


def tiling(wall, accent):
    im = wall.copy(); d = ImageDraw.Draw(im); bar(im, d, accent)
    window(d, 20, 52, 456, 468, accent, lines=7); window(d, 488, 52, 452, 228, accent, lines=6, active=False); window(d, 488, 292, 452, 228, accent, lines=6, active=False)
    return im


def easy(wall, accent):
    im = wall.copy(); d = ImageDraw.Draw(im)
    window(d, 90, 40, 470, 320, accent, True, 8, False); window(d, 330, 120, 520, 340, accent, True, 9); bar(im, d, accent, True)
    return im


def kernel(name):
    im = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(im); c = W // 2
    if name == "faster": d.polygon([(c + 40, 80), (c - 110, 290), (c - 10, 290), (c - 40, 460), (c + 110, 235), (c + 10, 235)], fill=art.OCHRE); return im
    d.polygon([(c, 90), (c + 130, 140), (c + 118, 300), (c, 430), (c - 118, 300), (c - 130, 140)], fill=SURFACE, outline=art.OCHRE, width=10)
    d.line([(c - 55, 260), (c - 12, 305), (c + 66, 205)], fill=art.OCHRE, width=20, joint="curve"); return im


def main():
    art.main()
    walls = SYSTEM / "usr/share/backgrounds/margay"; walls.mkdir(parents=True, exist_ok=True)
    jpg("wallpaper-default.png", walls / "default.jpg", quality=90); put("wallpaper-minimal.png", walls / "minimal.png")
    share = SYSTEM / "usr/share"; put("lock.png", share / "margay/lock.png")
    for m in ("looking", "happy"): put(f"cat-{m}.txt", share / f"margay/cats/{m}.txt")
    for m in ("curious", "worried"): put(f"mood-{m}-128.png", share / f"margay/cats/{m}.png")
    put("MargayMoods.otf", share / "fonts/margay/MargayMoods.otf") # the cat in the bar
    (SYSTEM / "etc/xdg/fastfetch/margay.txt").write_text("".join("$1" + l + "\n" for l in (OUT / "cat-awake.txt").read_text().splitlines()))
    put("logo.png", share / "pixmaps/margay-logo.png"); put("wordmark.png", share / "pixmaps/margay-wordmark.png")
    for s in (256, 128, 64, 48, 32, 16): put(f"logo-{s}.png", share / f"icons/hicolor/{s}x{s}/apps/margay.png")
    put("logo.png", INSTALLER / "logo.png"); put("welcome.png", INSTALLER / "welcome.png"); put("splash.png", ROOT / "archiso/syslinux/splash.png")
    # start menu; the unlock screen carries its picture inside the start file, so that one is small
    jpg("grub-background.png", GRUB / "background.jpg"); jpg("grub-background.png", ROOT / "archiso/grub/background.jpg"); jpg("grub-background.png", GRUB / "unlock.jpg", (1280, 720), 75)
    wall = Image.open(OUT / "wallpaper-default.png").resize((W, H), Image.LANCZOS)
    def save(im, name): im.resize((W // 2, H // 2), Image.LANCZOS).save(INSTALLER / f"{name}.png", optimize=True)
    for n, c in ACCENTS.items(): save(tiling(wall, "#" + c), f"accent-{n}")
    save(tiling(wall, art.OCHRE), "desktop-tiling"); save(easy(wall, art.OCHRE), "desktop-easy")
    for n in ("safer", "faster"): save(kernel(n), f"kernel-{n}")


if __name__ == "__main__":
    main(); print("Artwork is in place.")
