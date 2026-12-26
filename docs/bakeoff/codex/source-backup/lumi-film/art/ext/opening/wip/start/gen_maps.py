"""Painted ground maps for the start yard (36 m square, 4096 px): clean field, cracks and slab
joints, litter scraps, worn paint. Usage: python3 gen_maps.py OUT_DIR"""
import sys, os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import layout as L

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
N = L.MAP_PX
PPM = N / L.MAP_SIZE
rng = random.Random(11)
px = L.to_px

# --- clean field: 0.5 is the edge (blurred binary, thresholded in the shader: crisp at any size)
def clean_map(strokes, name):
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)
    w = 0.46 * PPM
    for (y, x0, x1) in strokes:
        a, b = px(x0, y), px(x1, y)
        d.rectangle([a[0], a[1] - w, b[0], b[1] + w], fill=255)
        d.ellipse([b[0] - w, b[1] - w, b[0] + w, b[1] + w], fill=255)
    im = im.filter(ImageFilter.GaussianBlur(5))
    im.save(os.path.join(out, name))
clean_map(L.sweep_strokes(), "clean.png")

# --- cracks + the pad's slab joints
im = Image.new("L", (N, N), 0)
d = ImageDraw.Draw(im)
def crack(x, y, ang, length, w, depth=0):
    pts = [px(x, y)]
    step = 0.12
    for i in range(int(length / step)):
        ang += rng.gauss(0, 0.22)
        x += math.cos(ang) * step; y += math.sin(ang) * step
        pts.append(px(x, y))
        if depth < 2 and rng.random() < 0.035:
            crack(x, y, ang + rng.choice([-1, 1]) * rng.uniform(0.5, 1.2), length * rng.uniform(0.2, 0.5), max(1, w - 1), depth + 1)
    d.line(pts, fill=255, width=w, joint="curve")
for i in range(150):
    crack(rng.uniform(L.MAP_X0, L.MAP_X0 + L.MAP_SIZE), rng.uniform(L.MAP_Y0, L.MAP_Y0 + L.MAP_SIZE),
          rng.uniform(0, 6.28), rng.uniform(2, 9), rng.choice([1, 2, 2, 3]))
for i in range(-3, 4):                       # 6 x 6 settled slabs, 3.5 m
    v = i * 3.5
    d.line([px(v, -L.PAD_HALF), px(v, L.PAD_HALF)], fill=255, width=4)
    d.line([px(-L.PAD_HALF, v), px(L.PAD_HALF, v)], fill=255, width=4)
im = im.filter(ImageFilter.GaussianBlur(0.7))
im.save(os.path.join(out, "cracks.png"))

# --- litter scraps (flat things too small to model: paper, card, leaves, wrappers)
im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
PAL = [(184, 169, 140)] * 5 + [(168, 135, 95)] * 4 + [(108, 80, 51)] * 4 + [(200, 193, 180)] * 2 + \
      [(120, 70, 55), (88, 100, 112), (90, 76, 60), (74, 60, 48), (138, 74, 42)]
def scrap(x, y, big=False):
    c = rng.choice(PAL)
    k = rng.uniform(0.75, 1.1)
    c = tuple(int(min(255, v * k)) for v in c) + (255,)
    s = rng.uniform(0.03, 0.09) * (2.2 if big else 1.0)
    a = rng.uniform(0, 6.28)
    kind = rng.random()
    cx, cy = px(x, y)
    if kind < 0.6:      # torn rectangle
        w, h = s * PPM, s * PPM * rng.uniform(0.5, 1.4)
        pts = []
        for (u, v) in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            u2 = u * w * rng.uniform(0.75, 1.0); v2 = v * h * rng.uniform(0.75, 1.0)
            pts.append((cx + u2 * math.cos(a) - v2 * math.sin(a), cy + u2 * math.sin(a) + v2 * math.cos(a)))
        d.polygon(pts, fill=c)
    else:               # leaf / flake
        r = s * PPM * 0.6
        n = rng.randint(5, 7)
        pts = [(cx + math.cos(a + i * 6.28 / n) * r * rng.uniform(0.5, 1.0) * 1.5, cy + math.sin(a + i * 6.28 / n) * r * rng.uniform(0.5, 1.0)) for i in range(n)]
        d.polygon(pts, fill=c)
for (hx, hy, hr, kind) in L.HEAPS:
    for i in range(int(520 * hr * hr)):
        scrap(rng.gauss(hx, hr * 0.95), rng.gauss(hy, hr * 0.95), rng.random() < 0.12)
for i in range(9000):
    scrap(rng.uniform(L.MAP_X0, L.MAP_X0 + L.MAP_SIZE), rng.uniform(L.MAP_Y0, L.MAP_Y0 + L.MAP_SIZE), rng.random() < 0.05)
im = im.filter(ImageFilter.GaussianBlur(0.5))
im.save(os.path.join(out, "scraps.png"))

# --- worn paint: a white arrow and lane dashes on the pad, a dull yellow line along the quay kerb
im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
WHITE = (196, 188, 172, 255); YEL = (184, 154, 58, 255)
def poly(pts, col): d.polygon([px(*p) for p in pts], fill=col)
import layout
c, dd, rr = L.view()
def P(t, s): return L.ts(t, s)
# arrow pointing to the bench, on the walk line, 9..11.6 m ahead of the camera
t0 = 8.6
poly([P(t0, -0.16), P(t0 + 1.9, -0.16), P(t0 + 1.9, -0.55), P(t0 + 2.9, 0.0), P(t0 + 1.9, 0.55), P(t0 + 1.9, 0.16), P(t0, 0.16)], WHITE)
for y in np.arange(-10.0, 10.0, 3.0):        # kerb line, dashed by wear
    poly([(-10.25, y), (-10.05, y), (-10.05, y + 2.4), (-10.25, y + 2.4)], YEL)
for x in np.arange(-10.0, 10.0, 3.0):        # pad edge, south and north
    poly([(x, -10.3), (x + 2.2, -10.3), (x + 2.2, -10.16), (x, -10.16)], WHITE)
    poly([(x, 10.3), (x + 2.2, 10.3), (x + 2.2, 10.16), (x, 10.16)], WHITE)
# bin bay corner marks
for (bx, by) in [(-5.9, 3.4), (-5.9, -4.1)]:
    poly([(bx, by), (bx - 1.2, by), (bx - 1.2, by + 0.14), (bx, by + 0.14)], YEL)
    sgn = -1 if by > 0 else 1
    poly([(bx, by), (bx, by + sgn * 1.2), (bx - 0.14, by + sgn * 1.2), (bx - 0.14, by)], YEL)
a = np.asarray(im).astype(np.float32)
ng = np.random.default_rng(3)
def fbm(n, octs):
    acc = np.zeros((n, n), np.float32)
    for o in octs:
        g = ng.random((o, o)).astype(np.float32)
        acc += np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC), np.float32) / 255.0 / len(octs)
    return acc
wear = fbm(N, [24, 96, 400, 1400])
a[..., 3] *= np.clip((wear - 0.42) * 5.0, 0.0, 1.0) * 0.8
Image.fromarray(a.astype(np.uint8)).save(os.path.join(out, "paint.png"))
print("maps ->", out)
