#!/usr/bin/env python3
"""Brings screenshots into the website: add_shots.py <folder with PNG files>
   Each NAME.png becomes docs/site/img/shots/NAME.webp and NAME-small.webp (half the size), without any metadata, and gets
   a line in shots.json. Write its "alt" there (what can be seen), and a "tab" if it belongs on the home page. A guide shows
   one with ![what can be seen](site/img/shots/NAME.webp). Then run make_site.py. Needs python-pillow."""
import json, sys
from pathlib import Path
from PIL import Image
here = Path(__file__).resolve().parent; out = here.parents[1]/"docs/site/img/shots"; out.mkdir(exist_ok=True)
shots = json.load(open(here/"shots.json"))
for f in sorted(Path(sys.argv[1]).glob("*.png")):
    im = Image.open(f).convert("RGB"); w, h = im.size
    im.save(out/f"{f.stem}.webp", quality=84, method=6)
    im.resize((w//2, h//2), Image.LANCZOS).save(out/f"{f.stem}-small.webp", quality=84, method=6)
    shots[f.stem] = {"alt": "", **shots.get(f.stem, {}), "w": w, "h": h}
    print(f"{f.stem:18}{w}x{h} {(out/f'{f.stem}.webp').stat().st_size//1024:5} KB" + ("" if shots[f.stem]["alt"] else "   needs an alt text in shots.json"))
(here/"shots.json").write_text(json.dumps(shots, indent=1, ensure_ascii=False) + "\n")
