"""Garden Row harbour (base 2, on the ocean): the quay, the old pier, the slipway and the terrace of houses.

    python3 harbour.py OUT_DIR [--shots quay,high,slip] [--res 1600x900] [--samples 128]
"""
import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gf_kit as K  # noqa: E402
import bpy  # noqa: E402
import bmesh  # noqa: E402


def args():
    a = sys.argv[1:]
    out = a[0] if a and not a[0].startswith("--") else "."
    opt = {"shots": "quay,high,slip", "res": "1600x900", "samples": "128"}
    for i, x in enumerate(a):
        if x.startswith("--") and i + 1 < len(a):
            opt[x[2:]] = a[i + 1]
    return out, opt


OUT, OPT = args()
RES = tuple(int(v) for v in OPT["res"].split("x"))
rng = random.Random(23)
SUN_EL, SUN_AZ = 8.5, 107.0
WATER = -1.3
K.HAZE.update(dist=420.0, max=0.8, strength=0.8, col=K.srgb("#c8aa98"))
sc = K.reset(RES, int(OPT["samples"]))
K.sky(SUN_EL, SUN_AZ, clouds=0.6, seed=9.0, strength=1.7, glow=1.6, zenith="#6a82ad")
K.sun(SUN_EL, SUN_AZ, strength=3.8, col="#ffc090")

CAMS = {
    # standing on the quay, looking along the row to the low sun
    "quay": dict(loc=(3.4, -15.0, 1.75), look=(1.2, 30.0, 0.7), lens=30),
    # from above the water: the whole base site
    "high": dict(loc=(-30.0, -20.0, 10.5), look=(9.0, 30.0, 0.0), lens=30),
    # low at the slipway: the boat, the water, the breakwater
    "slip": dict(loc=(7.0, 35.6, 0.55), look=(-6.0, 39.8, -0.9), lens=28),
}
SLIP = (34.0, 40.5)  # the slipway's span along the quay
MOUNDS = [(8.5, 3, 3.0, 4.0, 1.9), (9.5, 19, 3.5, 4.5, 2.4), (5, 48, 4, 5, 2.2), (10, 62, 5, 6, 3.0), (3.5, 78, 4, 6, 2.4),
          (11, -14, 4, 5, 2.4), (2.8, 9.5, 1.6, 2.2, 0.8), (9, 34, 2.4, 3, 1.3), (4, 100, 6, 8, 3.0), (11, 88, 4, 5, 2.0)]


def H(X, Y):
    X = np.asarray(X, dtype=float); Y = np.asarray(Y, dtype=float)
    z = np.zeros_like(X)
    for (cx, cy, rx, ry, h) in MOUNDS:
        z = z + h * np.exp(-(((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2))
    lump = (np.sin(X * 2.1 + np.sin(Y * 1.3) * 2.0) * np.cos(Y * 1.7 + np.sin(X * 0.9) * 2.0)
            + 0.6 * np.sin(X * 4.7 + 1.3) * np.sin(Y * 5.3 + 0.4))
    z = z + lump * 0.16 * np.clip(z, 0.0, 1.0)
    # the slipway: a ramp cut through the quay into the water
    inslip = 1.0 / (1.0 + np.exp(-(Y - SLIP[0]) * 6.0)) * 1.0 / (1.0 + np.exp((Y - SLIP[1]) * 6.0))
    ramp = np.minimum(0.0, -0.15 * (7.5 - X))
    z = z * (1.0 - inslip) + ramp * inslip
    # sea bed outside the quay wall
    z = np.where((X < -0.05) & (inslip < 0.5), -3.4, z)
    return z


def h1(x, y):
    return float(H(x, y))


K.ground(H, -14, 46, -60, 130, 0.3, K.m_ground(0.75, 0.14))
m = K.Mesh()
m.box((3000, 3000, 0.02), (-200, 300, WATER), K.m_water("#3c4658"))
m.to_object("Sea")
m = K.Mesh()
m.box((900, 900, 0.1), (495, 300, -0.1), K.m_asphalt(0.1))  # land far inland
m.box((300, 700, 0.1), (-80, 560, -0.1), K.m_asphalt(0.1))   # the far shore of the bay
m.to_object("FarLand")

# ---- quay wall, coping stones, the promenade of slabs
stone = K.m_concrete("#75675f", "quaystone", 0.55)
slab = K.m_concrete("#8c7671", "quayslab", 0.9)
q = K.Mesh()
for (y0, y1) in ((-60, SLIP[0] - 0.4), (SLIP[1] + 0.4, 130)):
    q.box((1.1, y1 - y0, 3.8), (-0.25, (y0 + y1) / 2, -1.74), stone)
    q.box((5.9, y1 - y0, 0.14), (3.15, (y0 + y1) / 2, 0.05), slab)
    yy = y0
    while yy < y1 - 0.5:  # coping stones, a few missing or knocked askew
        ln = min(rng.uniform(1.1, 1.7), y1 - yy)
        if rng.random() > 0.06:
            q.box((0.95, ln - 0.03, 0.2), (-0.2 + rng.gauss(0, 0.01), yy + ln / 2, 0.2), stone, rot=(0, rng.gauss(0, 0.012), rng.gauss(0, 0.008)))
        yy += ln
q.box((11.8, SLIP[1] - SLIP[0] - 0.2, 0.14), (1.72, (SLIP[0] + SLIP[1]) / 2, -0.835), slab, rot=(0, -math.atan(0.15), 0))  # the ramp
for sy in (SLIP[0] - 0.4, SLIP[1] + 0.4):  # slipway cheeks
    q.box((8.5, 0.7, 1.6), (3.6, sy, -0.72), stone)
q.to_object("Quay", 0.02)

# ---- railing along the edge: teal enamel, rusted, sections missing
teal = K.m_painted("#6f8f84", "teal_enamel", 0.7, 0.6, 0.5)
r = K.Mesh()
y = -58.0
while y < 128:
    if SLIP[0] - 1.5 < y < SLIP[1] + 0.5 or rng.random() < 0.22:
        y += 2.2
        continue
    lean = rng.gauss(0, 0.05)
    r.cyl(0.035, 0.035, 1.05, (0.42, y, 0.8), teal, rot=(0, lean, 0), seg=8)
    if not (SLIP[0] - 3.8 < y < SLIP[1]) and rng.random() > 0.15:
        for z in (0.78, 1.28):
            r.cyl(0.025, 0.025, 2.2, (0.42 + lean * (z - 0.3), y + 1.1, z), teal, rot=(math.pi / 2, 0, 0), seg=8)
    y += 2.2
iron = K.m_rust("bollard")
for y in range(-52, 128, 13):
    if SLIP[0] - 2 < y < SLIP[1] + 2:
        continue
    r.cyl(0.17, 0.14, 0.42, (-0.15, y + 0.6, 0.5), iron, seg=12)
    r.cyl(0.24, 0.2, 0.12, (-0.15, y + 0.6, 0.75), iron, seg=12)
r.to_object("Rail")

# ---- the old pier: pilings marching out, a few deck planks left near the quay
wood = K.m_wood(True)
p = K.Mesh()
for i in range(9):
    x = -2.2 - i * 2.7
    for sy in (10.2, 13.0):
        if rng.random() < 0.12 and i > 2:
            continue
        top = rng.uniform(-0.5, 0.25) if i > 3 else 0.15
        p.cyl(0.15, 0.17, top + 3.6, (x + rng.gauss(0, 0.08), sy + rng.gauss(0, 0.08), (top - 3.6) / 2),
              wood, rot=(rng.gauss(0, 0.05), rng.gauss(0, 0.05), 0), seg=10)
    if i < 3:
        p.box((0.2, 3.3, 0.16), (x, 11.6, 0.05), wood)
for k in range(11):
    if k in (4, 7, 8):
        continue
    p.box((0.24, 3.1, 0.05), (-0.9 - k * 0.3 - (0.0 if k < 9 else 0.1), 11.6 + rng.gauss(0, 0.04), 0.17), wood,
          rot=(0, 0, rng.gauss(0, 0.02)))
for y in (-22.0, -9.0, 22.5, 47.0, 58.0, 71.0, 90.0):  # mooring posts
    p.cyl(0.16, 0.18, 3.4, (-1.6, y, WATER + 0.1 + rng.uniform(-0.2, 0.5) - 0.9), wood, rot=(rng.gauss(0, 0.06), rng.gauss(0, 0.06), 0), seg=10)
p.to_object("Pier")

# ---- a skiff hauled half up the slipway
b = K.Mesh()
hullp = K.m_painted("#c9c1b0", "hull", 0.6, 0.6, 0.55)
vs = b.sphere(1.0, (0, 0, 0), hullp, scale=(2.3, 0.85, 0.62), seg=24)
bmesh.ops.delete(b.bm, geom=[v for v in vs if v.co.z > 0.02], context="VERTS")
for x in (-0.9, 0.5):
    b.box((0.26, 1.5, 0.04), (x, 0, -0.12), K.m_wood(False, "thwart"))
boat = b.to_object("Skiff")
sol = boat.modifiers.new("sol", "SOLIDIFY"); sol.thickness = 0.05; sol.offset = 1.0
bx, by = 1.6, 37.6
boat.location = (bx, by, h1(bx, by) + 0.62)
boat.rotation_euler = (math.radians(14), math.radians(-8.5), math.radians(8))

# ---- Garden Row: a terrace of brick houses facing the sea, each with a walled front bed
FRONT = 16.0
gm = K.Mesh()
wall = K.m_brick(-0.1, "bedwall")
cope = K.m_concrete("#8c7671", "trim")
soil = K.m_plain("soil", "#2e2620", 0.95, 0.0, 0.5)
doors = [K.m_painted(c, f"door{c}", 0.5, 0.3, 0.55) for c in ("#6f8f84", "#5a4c40", "#7a4a40", "#4f6272")]
y = -58.0
i = 0
while y < 120:
    d = rng.choice((7.6, 8.2, 9.0))
    fl = rng.choice((2, 2, 3, 3, 3, 4))
    w = 10.0
    yc = y + d / 2
    K.building(f"Row{i}", FRONT + w / 2, yc, w, d - 0.02, fl, rng, tone=rng.uniform(-0.22, 0.15), faces="W",
               shop=False, lit=0.0, ruin=(-1, rng.choice((-1, 1)), 4.0) if i in (2, 9) else None)
    n = max(2, int(d // 2.6)); pitch = d / n
    dy = yc - d / 2 + pitch  # between the first two windows
    gm.box((0.1, 1.0, 2.15), (FRONT - 0.02, dy, 1.2), doors[i % 4])
    gm.box((0.34, 1.3, 0.2), (FRONT - 0.2, dy, 0.1), cope)
    gm.box((0.3, 1.3, 0.24), (FRONT + 0.02, dy, 2.42), cope)
    # the bed: low wall, soil, what still grows
    for seg_y0, seg_y1 in ((yc - d / 2 + 0.15, dy - 0.75), (dy + 0.75, yc + d / 2 - 0.15)):
        ln = seg_y1 - seg_y0
        if ln < 0.6:
            continue
        cy = (seg_y0 + seg_y1) / 2
        gm.box((0.22, ln, 0.55), (FRONT - 2.3, cy, 0.27), wall)
        gm.box((0.3, ln + 0.04, 0.07), (FRONT - 2.3, cy, 0.58), cope)
        for ey in (seg_y0, seg_y1):
            gm.box((2.3, 0.22, 0.55), (FRONT - 1.15, ey, 0.27), wall)
        gm.box((2.1, ln - 0.2, 0.36), (FRONT - 1.15, cy, 0.2), soil)
        for _ in range(rng.randint(1, 3)):
            if rng.random() < 0.75:
                K.shrub(gm, rng, FRONT - rng.uniform(0.6, 1.7), rng.uniform(seg_y0 + 0.5, seg_y1 - 0.5), 0.36, rng.uniform(0.35, 0.75))
    y += d
    i += 1
gm.to_object("Gardens", 0.0)
pv = K.Mesh()
pv.box((2.2, 190, 0.16), (FRONT - 3.6, 35, 0.07), K.m_concrete("#8c7671", "pavement", 0.6))
pv.to_object("Pavement", 0.01)

# ---- the far shore and the breakwater
fm = K.Mesh()
fb = K.m_farblock()
for _ in range(120):
    if rng.random() < 0.5:   # inland behind the row
        x = rng.uniform(40, 330); y = rng.uniform(-200, 460)
    else:                    # round the bay to the north
        x = rng.uniform(-200, 40); y = rng.uniform(300, 560)
    hgt = rng.uniform(6, 14)
    fm.box((rng.uniform(9, 20), rng.uniform(9, 20), hgt), (x, y, hgt / 2), fb, rot=(0, 0, rng.uniform(-0.1, 0.1)))
rock = K.m_concrete("#5e5450", "breakwater")
for k in range(46):  # breakwater: a low arm of stone from the north shore
    t = k / 45.0
    x = -60 - 150 * t; y = 215 - 70 * t * t
    fm.box((6.5, 7.5, 2.6 + rng.uniform(-0.3, 0.3)), (x, y, WATER + 0.9), rock, rot=(rng.gauss(0, 0.03), rng.gauss(0, 0.03), rng.uniform(0, 3)))
fm.cyl(2.2, 1.5, 12.0, (-212, 146, WATER + 7.5), K.m_painted("#cfc8ba", "lighthouse", 0.3, 6.0, 0.6), seg=14)
fm.cyl(1.9, 1.9, 0.4, (-212, 146, WATER + 13.6), rock, seg=14)
fm.cyl(1.2, 1.2, 1.8, (-212, 146, WATER + 14.6), K.m_glass(0.0, "lantern"), seg=10)
fm.cyl(1.5, 0.2, 1.2, (-212, 146, WATER + 16.1), rock, seg=10)
fm.to_object("Far")

# ---- trash: heaps on the quay, and what the tide keeps against the wall
P = K.make_props(rng)


def keep_clear(x, y):
    for c in CAMS.values():
        if math.hypot(x - c["loc"][0], y - c["loc"][1]) < 2.6:
            return True
    if SLIP[0] - 1.0 < y < SLIP[1] + 1.0 and x < 8.5:
        return True
    return x < 0.9 or x > FRONT - 4.9


W_HEAP = {"crt": 2.5, "tower": 2, "box": 2.5, "box2": 2, "carton": 3, "bag": 2.5, "tyre": 2, "drum": 0.4, "fridge": 0.15,
          "washer": 0.25, "crate_b": 1.2, "crate_r": 0.8, "plank": 2, "bottle": 2, "can": 2, "keyboard": 1}
K.scatter(P, rng, h1, [(cx, cy, max(rx, ry) * 1.15, int(24 * h + 8)) for (cx, cy, rx, ry, h) in MOUNDS], W_HEAP, sink=0.05,
          avoid=keep_clear)
K.scatter(P, rng, h1, [(5, 0, 5, 40), (5, 25, 5, 40), (5, 55, 5, 40), (5, -30, 5, 30), (6.5, -7, 2.2, 22), (2.5, 4, 1.6, 12)],
          {"bottle": 3, "can": 3, "carton": 1.5, "keyboard": 0.6, "plank": 0.8, "bag": 0.7, "crate_b": 0.4, "crt": 0.5, "tyre": 0.4},
          sink=0.01, avoid=keep_clear)
LITTER = {"sheet_card": 4, "sheet_pale": 3, "sheet_grey": 3, "sheet_blue": 0.6, "bottle": 2, "can": 2, "carton": 1, "bag": 1.5,
          "keyboard": 0.5, "plank": 0.8, "tyre": 0.3}
K.scatter(P, rng, h1, [(cx, cy, max(rx, ry) * 1.35, int(110 * h)) for (cx, cy, rx, ry, h) in MOUNDS], LITTER, sink=0.01,
          avoid=keep_clear)
# floating: only things that float, low in the water, thick near the wall and the slipway mouth
for _ in range(150):
    near = rng.random() < 0.75
    x = -1.0 - (abs(rng.gauss(0, 2.6)) if near else rng.uniform(2, 45))
    y = rng.uniform(-40, 110) if near else rng.uniform(-20, 140)
    if SLIP[0] < y < SLIP[1] and x > -4:
        continue
    nm = rng.choices(("bottle", "plank", "crate_b", "crate_r", "carton", "can", "tyre", "drum"), (5, 3, 1, 1, 1.5, 2, 0.6, 0.5))[0]
    ob = P[nm][0]
    sinkd = {"bottle": 0.04, "plank": 0.02, "crate_b": 0.2, "crate_r": 0.2, "carton": 0.2, "can": 0.03, "tyre": 0.12, "drum": 0.6}[nm]
    rot = (rng.gauss(0, 0.12) + (math.pi / 2 if nm == "drum" else 0), rng.gauss(0, 0.12), rng.uniform(0, 6.28))
    K.instance(ob, (x, y, WATER - sinkd), rot, rng.uniform(0.9, 1.1))
# a faded marker buoy
bu = K.Mesh()
bm_ = K.m_painted("#9c4a34", "buoy", 0.5, 0.0, 0.5)
bu.sphere(0.42, (0, 0, 0), bm_, scale=(1, 1, 0.85), seg=16)
bu.cyl(0.03, 0.03, 0.7, (0, 0, 0.6), K.m_rust("buoyrod"), seg=6)
buoy = bu.to_object("Buoy")
buoy.location = (-14.0, 27.0, WATER + 0.12); buoy.rotation_euler = (0.12, -0.08, 0)

# ---- street furniture: dark lamp posts, the row's sign
for (x, y, ln) in ((6.6, -4, (0.03, -0.05)), (6.6, 21, (0.0, 0.09)), (6.7, 52, (-0.06, 0.02)), (6.6, 80, (0.02, 0.2))):
    K.lamp_post(x, y, lean=ln, on=False)
K.sign_board("GARDEN ROW", (6.3, 12.5, 0.0), yaw=math.radians(6), width=3.4, h=2.9)

os.makedirs(OUT, exist_ok=True)
for name in OPT["shots"].split(","):
    c = CAMS[name]
    K.camera(c["loc"], c["look"], c["lens"], c.get("dof"), c.get("fstop", 4.0))
    K.render(os.path.join(OUT, f"harbour_{name}.jpg"))
