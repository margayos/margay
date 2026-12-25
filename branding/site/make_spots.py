#!/usr/bin/env python3
"""Cuts the painted cat into single spots and packs them into docs/site/spots.js. Needs numpy, scipy, pillow.
   Only needed when the painting changes."""
import base64, io
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
here = Path(__file__).resolve().parent
W, H, PAD = 1920, 1080, 2
a = np.asarray(Image.open(here.parent/"out/wallpaper-default.png").convert("RGB").resize((W, H), Image.LANCZOS)).astype(float)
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
alpha = np.clip((m-30)/46, 0, 1)
rgb = np.clip((a-14*(1-alpha[..., None]))/np.maximum(alpha[..., None], .05), 0, 255)
out = []
def piece(y0, y1, x0, x1, keep):
    al = alpha[y0:y1, x0:x1]*keep
    if al.sum() < 12: return
    c = rgb[y0:y1, x0:x1]; r, g = (c[..., 0]*al).sum(), (c[..., 1]*al).sum()
    out.append((x0, y0, x1-x0, y1-y0, int(g/r > .54), np.dstack([c, al*255]).astype("uint8")))
for i, (ys, xs) in enumerate([b or (None, None) for b in box], 1):
    if ys is None or size[i-1] < 14: continue
    y0, y1, x0, x1 = max(ys.start-PAD, 0), min(ys.stop+PAD, H), max(xs.start-PAD, 0), min(xs.stop+PAD, W)
    l = lab[y0:y1, x0:x1]; me = l == i
    keep = nd.binary_dilation(me, iterations=PAD) & ((l == 0) | me)
    piece(y0, y1, x0, x1, keep)
order = sorted(range(len(out)), key=lambda i: -out[i][3])
AW, x, y, row, pos = 1280, 0, 0, 0, {}
for i in order:
    w, h = out[i][2]+1, out[i][3]+1
    if x+w > AW: x, y, row = 0, y+row, 0
    pos[i] = (x, y); x += w; row = max(row, h)
AH = y+row; atlas = np.zeros((AH, AW, 4), "uint8"); data = []
for i, (px, py, w, h, ochre, im) in enumerate(out):
    u, v = pos[i]; atlas[v:v+h, u:u+w] = im; data += [px, py, w, h, u, v, ochre, 0]
b = io.BytesIO(); Image.fromarray(atlas).save(b, "WEBP", quality=48, alpha_quality=55, method=6)
e = lambda x: base64.b64encode(x).decode()
js = f'SPOTS({{n:{len(out)},w:{AW},h:{AH},d:"{e(np.array(data, "<u2").tobytes())}",i:"data:image/webp;base64,{e(b.getvalue())}"}})'
(here.parents[1]/"docs/site/spots.js").write_text(js)
print(len(out), "spots, atlas", AW, AH, "webp", len(b.getvalue()), "file", len(js), "ochre", sum(o[4] for o in out), "biggest", int(size.max()))
# proof: put together again, it must look like the original
back = np.zeros((H, W, 3))
for (px, py, w, h, *_), i in zip(out, range(len(out))):
    u, v = pos[i]; t = atlas[v:v+h, u:u+w].astype(float); al = t[..., 3:]/255; back[py:py+h, px:px+w] = back[py:py+h, px:px+w]*(1-al)+t[..., :3]*al
print("average difference from the original, 0-255:", round(float(np.abs(back-np.where(alpha[..., None] > 0, a, 0)).mean()), 2))
