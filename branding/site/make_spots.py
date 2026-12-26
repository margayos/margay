#!/usr/bin/env python3
"""Cuts the painted cat into single spots and packs them into docs/site/art/, once for each size of screen, together with
   the still pictures for browsers that don't get the moving one. Needs numpy, scipy, pillow. Only needed when the painting changes.
   The sizes are 1920 pixels times SIZES. Every size has the same spots in the same places, so page.js can change to a
   sharper one while they move. It also has the list of sizes: change both."""
import base64, io, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
here = Path(__file__).resolve().parent
W, H, PAD = 1920, 1080, 2
SIZES = {.75: 52, 1: 48, 1.5: 44, 2: 38}   # size: WebP quality. The painting itself is 2720 pixels wide, so 2 is a careful enlargement
GRID = 4                                # spots start and end on whole pixels in every size
a = np.asarray((art := Image.open(here.parent/"margay-b.jpg").convert("RGB")).resize((W, H), Image.LANCZOS)).astype(float)
m = a.max(2)
lab, n = nd.label(m > 64, np.ones((3, 3)))
# strokes that touch each other: shrink until they come apart, then give every pixel back to the nearest piece
for shrink in (1, 2, 3, 4):
    big = [i for i, c in enumerate(np.bincount(lab.ravel())) if i and c > 1500]
    for i in big:
        ys, xs = nd.find_objects((lab == i).astype(int))[0]; me = lab[ys, xs] == i
        core, k = nd.label(nd.binary_erosion(me, iterations=shrink), np.ones((3, 3)))
        core = np.where(np.isin(core, [q for q in range(1, k+1) if (core == q).sum() >= 25]), core, 0)
        parts = [q for q in np.unique(core) if q]
        if len(parts) < 2: continue
        near = nd.distance_transform_edt(core == 0, return_distances=False, return_indices=True); core = core[tuple(near)]
        view = lab[ys, xs]
        for q in parts[1:]: n += 1; view[me & (core == q)] = n
size = np.bincount(lab.ravel(), minlength=n+1)[1:]; box = nd.find_objects(lab, n)
def paint(s):
    """The painting in this size: colours without the dark ground, and how solid each pixel is."""
    a = np.asarray(art.resize((round(W*s), round(H*s)), Image.LANCZOS)).astype(float); m = a.max(2)
    al = np.clip((m-30)/46, 0, 1) if s < 2 else np.clip((m-42)/34, 0, 1)   # enlarged edges are soft: make them steeper
    return np.clip((a-14*(1-al[..., None]))/np.maximum(al[..., None], .05), 0, 255), al
rgb, alpha = paint(1); spots = []
for i, b in enumerate(box, 1):
    if b is None or size[i-1] < 14: continue
    ys, xs = b
    y0, y1, x0, x1 = (max(ys.start-PAD, 0)//GRID*GRID, min(-(-(ys.stop+PAD)//GRID)*GRID, H), max(xs.start-PAD, 0)//GRID*GRID, min(-(-(xs.stop+PAD)//GRID)*GRID, W))
    l = lab[y0:y1, x0:x1]; me = l == i; keep = nd.binary_dilation(me, iterations=PAD) & ((l == 0) | me)
    al = alpha[y0:y1, x0:x1]*keep
    if al.sum() < 12: continue
    c = rgb[y0:y1, x0:x1]; spots.append((x0, y0, x1-x0, y1-y0, int((c[..., 1]*al).sum()/(c[..., 0]*al).sum() > .54), keep))
AW, x, y, row, pos = 1280, 0, 0, 0, {}   # with a gap between them, or a spot shows a thin line of the one next to it
for i in sorted(range(len(spots)), key=lambda i: -spots[i][3]):
    w, h = spots[i][2:4]
    if x+w > AW: x, y, row = 0, y+row, 0
    pos[i] = (x, y); x += w+GRID; row = max(row, h+GRID)
AH = y+row; e = lambda x: base64.b64encode(x).decode()
data = e(np.array([(*p[:4], *pos[i], p[4], 0) for i, p in enumerate(spots)], "<u2").tobytes())
to = here.parents[1]/"docs/site/art"; to.mkdir(exist_ok=True)
print(len(spots), "spots,", sum(p[4] for p in spots), "ochre, the biggest", int(size.max()), "pixels")
for s, q in SIZES.items():
    rgb, alpha = paint(s); atlas = np.zeros((round(AH*s), round(AW*s), 4), "uint8"); px = lambda v: round(v*s); back = np.zeros((px(H), px(W), 3))
    for i, (x0, y0, w, h, _, keep) in enumerate(spots):
        where = np.s_[px(y0):px(y0+h), px(x0):px(x0+w)]; u, v = pos[i]
        k = np.asarray(Image.fromarray(keep.astype("uint8")*255).resize((px(w), px(h)), Image.BILINEAR))/255 if s != 1 else keep
        atlas[px(v):px(v+h), px(u):px(u+w)] = np.dstack([rgb[where], alpha[where]*np.clip(k*2, 0, 1)*255])
    b = io.BytesIO(); Image.fromarray(atlas).save(b, "WEBP", quality=q, alpha_quality=55, method=6)
    js = f'SPOTS({{s:{s},n:{len(spots)},w:{AW},h:{AH},d:"{data}",i:"data:image/webp;base64,{e(b.getvalue())}"}})'; (to/f"spots-{s}.js").write_text(js)
    # proof: put together again, it must look like the painting
    t = np.asarray(Image.open(b).convert("RGBA")).astype(float)
    for i, (x0, y0, w, h, *_) in enumerate(spots):
        u, v = pos[i]; f = t[px(v):px(v+h), px(u):px(u+w)]; al = f[..., 3:]/255; where = np.s_[px(y0):px(y0+h), px(x0):px(x0+w)]; back[where] = back[where]*(1-al)+f[..., :3]*al
    if len(sys.argv) > 1: Image.fromarray(np.clip(back+14*(back.max(2, keepdims=True) < 14), 0, 255).astype("uint8")).save(f"{sys.argv[1]}/proof-{s}.png")
    want = np.asarray(art.resize((px(W), px(H)), Image.LANCZOS)).astype(float)
    print(f"{s:4}: {px(W)} wide, atlas {atlas.shape[1]}x{atlas.shape[0]}, file {len(js)//1024} KB, average difference {np.abs(back-np.where(alpha[..., None] > 0, want, 0)).mean():.2f} of 255")
# the still pictures: the whole painting, and the square with the cat for phones
for w in (1280, 1920, 2720): art.resize((w, w*9//16), Image.LANCZOS).save(to/f"still-{w}.webp", quality=74, method=6)
k = art.width/W; square = art.crop([round(v*k) for v in (930, 90, 1920, 1080)])
for w in (700, 1000, 1400): square.resize((w, w), Image.LANCZOS).save(to/f"phone-{w}.webp", quality=74, method=6)
print(", ".join(f"{f.name} {f.stat().st_size//1024} KB" for f in sorted(to.glob("*.webp"))))
