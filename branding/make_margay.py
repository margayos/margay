#!/usr/bin/env python3
"""Draw every Margay logo, wallpaper and mood into out/ and svg/.
make_assets.py runs this and then puts the results in their places in the system."""
import math, re
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont
H = Path(__file__).resolve().parent; OUT = H/"out"; SVG = H/"svg"; SRC = next(p for p in (H/"margay-b.jpg", H.parent/"nano-banana/margay-b.jpg") if p.exists())
NIGHT, BARK, RUST, OCHRE, BONE = "#0E0D0C", "#43301F", "#B4472A", "#E5A63F", "#F3E6CF"
INTER = Path("/usr/share/fonts/inter/Inter.ttc")

# ---------- the cat, on a 200 x 200 grid ----------
HEAD = "M36 148C28 128 28 108 36 92C24 70 22 48 32 36C44 28 64 40 78 60C92 55 108 55 122 60C136 40 156 28 168 36C178 48 176 70 164 92C172 108 172 128 164 148Z"
EDGE = "M8 146L192 146L192 161L8 161Z"
EARS = ["M43 74C36 62 35 52 40 48C46 46 56 54 63 64C55 67 48 70 43 74Z"]
STRIPES = ["M96 52L104 52L102 88L98 88Z", "M80 56L88 53L93 82L90 84Z", "M120 56L112 53L107 82L110 84Z"]
EYE = "M44 124C48 104 62 96 74 100C86 104 92 114 93 126C84 138 72 142 60 140C52 138 46 132 44 124Z"
SHUT = "M43 114C50 140 86 144 95 119L87 115C80 131 59 128 52 110Z"
GLAD = "M43 131C48 100 88 98 95 129L86 132C80 113 58 114 52 134Z"
def flip(d): return re.sub(r"(-?[\d.]+) (-?[\d.]+)", lambda m: f"{200-float(m[1]):g} {m[2]}", d)
def oval(x, y, a, b): k=.5523; return f"M{x} {y-b}C{x+a*k:g} {y-b} {x+a} {y-b*k:g} {x+a} {y}C{x+a} {y+b*k:g} {x+a*k:g} {y+b} {x} {y+b}C{x-a*k:g} {y+b} {x-a} {y+b*k:g} {x-a} {y}C{x-a} {y-b*k:g} {x-a*k:g} {y-b} {x} {y-b}Z"
def both(d): return [d, flip(d)]
# worried: ears laid back, inner brows up, a drop of sweat
FLAT = "M36 148C27 134 27 122 34 110C18 114 2 106 -8 90C10 72 36 63 60 66C72 54 86 50 100 50C114 50 128 54 140 66C164 63 190 72 208 90C198 106 182 114 166 110C173 122 173 134 164 148Z"
BENT = "M13 90C24 79 38 75 53 76C47 88 32 97 13 90Z"
SAD = "M41 131C45 112 62 99 87 95C95 106 96 120 92 131C82 142 66 144 54 141C47 139 42 136 41 131Z"
DROP = "M206 6C216 22 222 30 222 39C222 49 215 55 206 55C197 55 190 49 190 39C190 30 196 22 206 6Z"
def cat(mood="awake", small=False):
    """Returns (add, cut, add again) lists of paths. small = fewer details, for 32 px and below."""
    if mood == "worried": return [FLAT, EDGE], ([] if small else both(BENT)+["M97 46L103 46L102 84L98 84Z"]+[x.replace("56L", "54L") for x in STRIPES[1:]])+both(SAD), both(oval(72, 121, 11, 13))
    cut = [] if small else EARS + [flip(e) for e in EARS] + STRIPES
    if mood == "asleep": return [HEAD, EDGE], cut+[SHUT, flip(SHUT)], []
    if mood == "happy": return [HEAD, EDGE], cut+[GLAD, flip(GLAD)], []
    dx, a, b = {"awake": (0, 7.5, 17), "looking": (8, 7, 13), "curious": (0, 14.5, 17)}[mood]
    if small == "tiny": return [HEAD, EDGE], cut+[EYE, flip(EYE)], []  # 16 px: plain eyes stay readable
    if small: a, b = max(a, 9), 18
    pup = [oval(70+dx, 120, a, b), oval(130+dx, 120, a, b)]
    return [HEAD, EDGE], cut+[EYE, flip(EYE)], pup
def points(d):
    out, x, y = [], 0, 0
    for c, a in re.findall(r"([MLCZ])([^MLCZ]*)", d):
        n = [float(v) for v in re.findall(r"-?[\d.]+", a)]
        if c in "ML": x, y = n; out.append((x, y))
        for i in range(0, len(n) if c == "C" else 0, 6):
            p = n[i:i+6]
            for k in range(1, 25):
                t = k/24; u = 1-t
                out.append((u**3*x+3*u*u*t*p[0]+3*u*t*t*p[2]+t**3*p[4], u**3*y+3*u*u*t*p[1]+3*u*t*t*p[3]+t**3*p[5]))
            x, y = p[4], p[5]
    return out
def mask(size, mood="awake", small=None, zoom=1.0, dy=3.5):
    small = ("tiny" if size <= 16 else size <= 32) if small is None else small
    S = size*(16 if size <= 64 else 4); m = Image.new("L", (S, S), 0); d = ImageDraw.Draw(m); k = S/200*zoom; o = S*(1-zoom)/2
    for paths, v in zip(cat(mood, small), (255, 0, 255)):
        for p in paths: d.polygon([(x*k+o, (y+dy)*k+o) for x, y in points(p)], fill=v)
    return m.resize((size, size), Image.LANCZOS)
def mark(size, color=OCHRE, **k):
    im = Image.new("RGBA", (size, size), color); im.putalpha(mask(size, **k)); return im
def svg(color, mood="awake", tile=None, small=False):
    a, c, p = cat(mood, small); g = lambda ps, f: f'<path fill="{f}" d="{"".join(ps)}"/>' if ps else ""
    cuts = "".join(f'<path d="{x}"/>' for x in c)
    t = f'<rect width="200" height="200" rx="44" fill="{tile}"/>' if tile else ""
    body = (f'<defs><mask id="m" maskUnits="userSpaceOnUse" x="0" y="0" width="200" height="200">{"".join(f"<path fill=%s d=%s/>" % (chr(34)+"#fff"+chr(34), chr(34)+x+chr(34)) for x in a)}<g fill="#000">{cuts}</g>{g(p, "#fff")}</mask></defs>'
            f'<rect width="200" height="200" fill="{color}" mask="url(#m)"/>')
    tr = 'translate(24 27) scale(.76)' if tile else 'translate(0 3.5)'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" role="img" aria-label="Margay logo">{t}<g transform="{tr}">{body}</g></svg>\n'
# ---------- the cat in the bar: very small, and one letter of a font for each mood, so that it takes on any colour ----------
UP = "M36 148C28 128 28 110 35 94C22 66 20 30 32 12C50 14 68 36 79 59C92 54 108 54 121 59C132 36 150 14 168 12C180 30 178 66 165 94C172 110 172 128 164 148Z"
Z = "M184 2L226 2L226 13L201 39L227 39L227 51L182 51L182 40L207 14L184 14Z"
DOZE = "M41 112C48 144 88 148 96 118L84 113C78 131 60 128 54 108Z"; JOY = "M41 133C46 97 90 95 96 131L83 135C78 114 60 115 54 138Z"
BAR = {"awake": ([HEAD, EDGE], both(EYE), both(oval(70, 120, 9, 18))), "asleep": ([HEAD, EDGE, Z], both(DOZE), []), "happy": ([HEAD, EDGE], both(JOY), []),
       "curious": ([UP, EDGE], both(oval(69, 118, 25, 25)), both(oval(70, 116, 13, 14))), "worried": ([FLAT, EDGE, DROP], both(SAD), both(oval(72, 121, 11, 13)))}
def font(path):
    """The letters U+10CA70 and following, in the order of BAR"""
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.recordingPen import RecordingPen
    from fontTools.pens.reverseContourPen import ReverseContourPen
    from fontTools.pens.t2CharStringPen import T2CharStringPen
    WIDE, k = 1190, 5; glyphs = {}
    def outline(d, pen, solid):
        area = sum(a[0]*b[1]-b[0]*a[1] for a, b in zip(points(d), points(d)[1:]+points(d)[:1])); rec = RecordingPen() # solid one way round, holes the other
        for c, a in re.findall(r"([MLCZ])([^MLCZ]*)", d):
            n = [float(v) for v in re.findall(r"-?[\d.]+", a)]; p = [((x+9)*k, (155-y)*k) for x, y in zip(n[::2], n[1::2])]
            if c == "M": rec.moveTo(p[0])
            elif c == "L": rec.lineTo(p[0])
            elif c == "C": [rec.curveTo(*p[i:i+3]) for i in range(0, len(p), 3)]
            else: rec.closePath()
        rec.replay(pen if (area > 0) == solid else ReverseContourPen(pen))
    for m, (add, cut, again) in {".notdef": ([], [], []), **BAR}.items():
        pen = T2CharStringPen(WIDE, None); [outline(d, pen, True) for d in add]; [outline(d, pen, False) for d in cut]; [outline(d, pen, True) for d in again]; glyphs[m] = pen.getCharString()
    fb = FontBuilder(1000, isTTF=False); fb.setupGlyphOrder(list(glyphs)); fb.setupCharacterMap({0x10CA70+i: m for i, m in enumerate(BAR)})
    fb.setupCFF("MargayMoods", {"FullName": "Margay Moods"}, glyphs, {}); fb.setupHorizontalMetrics({g: (WIDE, 0) for g in glyphs}); fb.setupHorizontalHeader(ascent=780, descent=-60)
    fb.setupNameTable({"familyName": "Margay Moods", "styleName": "Regular", "psName": "MargayMoods", "copyright": "MargayOS"}); fb.setupOS2(sTypoAscender=780, sTypoDescender=-60, usWinAscent=780, usWinDescent=60, achVendID="MRGY"); fb.setupPost()
    fb.font["head"].created = fb.font["head"].modified = 0; fb.font.recalcTimestamp = False; fb.save(path)
def name(size): return ImageFont.truetype(str(H/"font/DelaGothicOne-Regular.ttf"), size)
def inter(size, style="Medium"):
    for i in range(40):
        try: f = ImageFont.truetype(str(INTER), size, index=i)
        except OSError: break
        if f.getname() == ("Inter", style): return f
    return ImageFont.truetype(str(INTER), size)
def wordmark(h, color, text="MargayOS"):
    f = name(round(h*.72)); w = round(f.getlength(text)); im = Image.new("RGBA", (round(h*1.16)+w+20, h), (0, 0, 0, 0))
    m = mark(h, color); im.paste(m, (0, 0), m); ImageDraw.Draw(im).text((round(h*1.12), round(h*.80)), text, font=f, fill=color, anchor="ls")
    return im.crop(im.getbbox())
def scene(mood, zzz=False):
    """The cat peeking over the bottom edge of the screen."""
    W, T, s = 2560, 1440, 620; im = Image.new("RGB", (W, T), NIGHT); m = mark(s, mood=mood); d = ImageDraw.Draw(im)
    im.paste(m, (W-s-220, T-round(s*(146+3.5)/200)-46), m); d.rectangle([0, T-46, W, T], fill=OCHRE)
    if zzz:
        for x, y, z, c in ((2170, 1010, 54, "#8A6A33"), (2232, 926, 80, "#B78738"), (2322, 806, 116, OCHRE)): d.text((x, y), "z", font=name(z), fill=c, anchor="ls")
    return im
# Terminal cat, drawn by hand dot by dot: two rows of dots make one line of text. The digits 1 to 4 are the rows of each eye, filled in per mood.
FACE = """
...##................##...
..####..............####..
..##.##............##.##..
..##..##.##.##.##.##..##..
..###..#.##.##.##.#..###..
...####################...
...####################...
..######################..
..###1111111##1111111###..
..###2222222##2222222###..
..###3333333##3333333###..
..###4444444##4444444###..
..######################..
..######################..
##########################
##########################
""".split()
PIX = {"awake": ("#.....#", "...#...", "...#...", "#.....#"), "looking": ("#.....#", "....##.", "....##.", "#.....#"),
       "curious": ("#.....#", "..###..", "..###..", "#.....#"), "happy": ("##...##", "#.###.#", ".#####.", "#######"), "asleep": ("#######", ".#####.", "#.###.#", "##...##")}
MOODS = ("asleep", "looking", "happy", "curious", "worried")
def blocks(mood):
    g = []
    for row in FACE:
        for n in "1234": row = row.replace(n*7, PIX[mood][int(n)-1])
        g.append(row)
    return "\n".join("".join({"##": "█", "#.": "▀", ".#": "▄", "..": " "}[a+b] for a, b in zip(g[y], g[y+1])).rstrip() for y in range(0, len(g), 2))+"\n"
def main():
    for d in (OUT, SVG): d.mkdir(exist_ok=True)
    # logo files
    mark(512).save(OUT/"logo.png")
    for s in (256, 128, 64, 48, 32, 16): mark(s).save(OUT/f"logo-{s}.png")
    for n, c in (("ochre", OCHRE), ("night", NIGHT), ("bone", BONE)): (SVG/f"logo-{n}.svg").write_text(svg(c))
    (SVG/"logo-small.svg").write_text(svg(OCHRE, small=True)); (SVG/"app-icon.svg").write_text(svg(NIGHT, tile=RUST))
    for m in MOODS: (SVG/f"mood-{m}.svg").write_text(svg(OCHRE, m)); mark(512, mood=m).save(OUT/f"mood-{m}.png")
    wm = wordmark(400, OCHRE); wm.resize((round(wm.width*102/wm.height), 102), Image.LANCZOS).save(OUT/"wordmark.png")
    wordmark(400, NIGHT).save(OUT/"wordmark-dark-large.png"); wm.save(OUT/"wordmark-large.png")
    # wallpapers
    art = Image.open(SRC).convert("RGB"); art.resize((2560, 1440), Image.LANCZOS).save(OUT/"wallpaper-default.png")
    scene("awake").save(OUT/"wallpaper-minimal.png"); scene("asleep", zzz=True).save(OUT/"lock.png")
    # moods: notification icons, and cats for the terminal (plain text; colour is up to the caller)
    for m in MOODS: mark(128, mood=m, small=False).save(OUT/f"mood-{m}-128.png")
    font(OUT/"MargayMoods.otf")
    for m in PIX: (OUT/f"cat-{m}.txt").write_text(blocks(m))
    # start menu and USB menu backgrounds: dark in the middle, where the menu sits
    g = Image.blend(Image.new("RGB", (2560, 1440), NIGHT), art.resize((2560, 1440), Image.LANCZOS), .5)
    v = Image.new("L", g.size, 0); ImageDraw.Draw(v).ellipse([480, 213, 2080, 1227], fill=255)
    Image.composite(Image.new("RGB", g.size, NIGHT), g, v.filter(ImageFilter.GaussianBlur(213))).save(OUT/"grub-background.png")
    sp = Image.new("RGB", (640, 480), NIGHT); m = mark(110); sp.paste(m, (265, 18), m)
    ImageDraw.Draw(sp).text((320, 146), "MargayOS", font=name(28), fill=BONE, anchor="mm"); sp.save(OUT/"splash.png")
    wel = Image.new("RGB", (1600, 900), NIGHT); m = mark(360); wel.paste(m, (620, 110), m); d = ImageDraw.Draw(wel)
    d.text((800, 550), "MargayOS", font=name(104), fill=OCHRE, anchor="mm"); d.text((800, 668), "Sharp. Light. Yours.", font=inter(38), fill=BONE, anchor="mm"); wel.save(OUT/"welcome.png")
    # GitHub and website
    av = Image.new("RGB", (500, 500), RUST); m = mark(480, NIGHT); av.paste(m, (10, 10), m); av.save(OUT/"github-avatar.png")
    Image.open(OUT/"logo-48.png").save(OUT/"favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)], append_images=[Image.open(OUT/"logo-16.png"), Image.open(OUT/"logo-32.png")])
    a2 = art.resize((1280, 720), Image.LANCZOS).crop((0, 40, 1280, 680)); so = Image.new("RGB", (1280, 640)); so.paste(a2.crop((0, 0, 150, 640)).transpose(Image.FLIP_LEFT_RIGHT), (0, 0)); so.paste(a2, (150, 0)); d = ImageDraw.Draw(so); m = mark(120); so.paste(m, (70, 96), m)
    d.text((67, 300), "MargayOS", font=name(88), fill=OCHRE, anchor="ls"); d.text((70, 368), "Sharp. Light. Yours.", font=inter(32), fill=BONE, anchor="ls"); so.save(OUT/"github-preview.png")
if __name__ == "__main__": main(); print(len(list(OUT.iterdir())), "files in", OUT)
