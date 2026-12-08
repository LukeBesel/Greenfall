"""Crash town: the trash-buried street where Lumi's pod comes down (film shots impact, dust, hatch, look).

    python3 crash_town.py OUT_DIR [--shots wide,low,door] [--res 1600x900] [--samples 128]
"""
import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gf_kit as K  # noqa: E402
import bpy  # noqa: E402


def args():
    a = sys.argv[1:]
    out = a[0] if a and not a[0].startswith("--") else "."
    opt = {"shots": "wide,low,door", "res": "1600x900", "samples": "128"}
    for i, x in enumerate(a):
        if x.startswith("--") and i + 1 < len(a):
            opt[x[2:]] = a[i + 1]
    return out, opt


OUT, OPT = args()
RES = tuple(int(v) for v in OPT["res"].split("x"))
rng = random.Random(11)
SUN_EL, SUN_AZ = 11.0, 92.5
K.HAZE.update(dist=360.0, max=0.75, strength=0.75, col=K.srgb("#c4aa9a"))
sc = K.reset(RES, int(OPT["samples"]))
K.sky(SUN_EL, SUN_AZ, clouds=0.62, seed=4.0, strength=1.7, glow=1.4, zenith="#6a82ad")
K.sun(SUN_EL, SUN_AZ, strength=3.6, col="#ffc090")

CAMS = {
    # the yard seen from a first-floor height: furrow, pod, the street running to the sun
    "wide": dict(loc=(-2.6, -8.5, 4.4), look=(3.4, 22.0, 0.9), lens=34),
    "pod": dict(loc=(9.5, 15.0, 2.2), look=(4.0, 22.0, 1.4), lens=35),
    # low over the wet ground toward the open door
    "low": dict(loc=(7.7, 12.6, 1.0), look=(4.3, 21.6, 1.0), lens=36, dof=9.3, fstop=5.6),
    # from the pod's shoulder: what Lumi sees
    "door": dict(loc=(8.3, 23.6, 2.7), look=(2.6, 2.0, 0.2), lens=26),
}

POD = (4.0, 22.0)
FUR_A = (-3.5, -4.0)  # where the pod first touched
MOUNDS = [  # cx, cy, rx, ry, h : heaps against the walls, a few in the street
    (-11, 2, 5, 6, 3.6), (-12, 14, 4, 6, 2.6), (-10.5, 27, 5, 7, 4.2), (-12, 42, 5, 8, 3.2), (-9, 58, 6, 8, 3.8),
    (12, -2, 5, 5, 3.0), (12.5, 10, 4, 5, 2.4), (11, 33, 5, 7, 3.9), (12, 48, 5, 7, 2.8), (10, 66, 6, 9, 4.4),
    (-2, 40, 4, 5, 1.7), (3, 55, 5, 6, 2.3), (-4, 74, 7, 8, 3.0), (6, 86, 8, 8, 3.4), (-14, -12, 6, 5, 2.2),
    (-3.5, -12, 3, 2.5, 0.9), (-10, -30, 6, 8, 3.8), (11, -24, 5, 7, 3.2), (-3, -46, 7, 6, 2.6), (9, -52, 6, 8, 4.0),
    (-11, -62, 6, 8, 3.4), (2, -72, 9, 6, 3.6),
]


def H(X, Y):
    X = np.asarray(X, dtype=float); Y = np.asarray(Y, dtype=float)
    z = np.zeros_like(X)
    for (cx, cy, rx, ry, h) in MOUNDS:
        z = z + h * np.exp(-(((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2))
    lump = (np.sin(X * 2.1 + np.sin(Y * 1.3) * 2.0) * np.cos(Y * 1.7 + np.sin(X * 0.9) * 2.0)
            + 0.6 * np.sin(X * 4.7 + 1.3) * np.sin(Y * 5.3 + 0.4))
    z = z + lump * 0.16 * np.clip(z, 0.0, 1.0)
    # the furrow the pod ploughed, deeper toward the pod, with thrown-up rims
    ax, ay = FUR_A; bx, by = POD
    vx, vy = bx - ax, by - ay
    L2 = vx * vx + vy * vy
    t = np.clip(((X - ax) * vx + (Y - ay) * vy) / L2, 0.0, 1.0)
    dist = np.hypot(X - (ax + t * vx), Y - (ay + t * vy))
    tt = ((X - ax) * vx + (Y - ay) * vy) / L2
    along = np.clip(tt * 1.4, 0.0, 1.0) * (tt < 1.02)
    z = z + along * (-0.75 * np.exp(-(dist / 1.3) ** 2) + 0.42 * np.exp(-((dist - 2.2) / 0.8) ** 2))
    # the berm pushed up ahead of the pod
    ux, uy = vx / math.sqrt(L2), vy / math.sqrt(L2)
    z = z + 0.7 * np.exp(-(((X - bx - ux * 2.3) / 2.2) ** 2 + ((Y - by - uy * 2.3) / 1.5) ** 2))
    return z


def h1(x, y):
    return float(H(x, y))


K.ground(H, -42, 42, -84, 110, 0.3, K.m_ground(0.75, 0.14))
# far ground past the mesh
far = K.Mesh()
far.box((1600, 1600, 0.1), (0, 300, -0.12), K.m_asphalt(0.1))
far.to_object("FarGround")

# ---- the street: two rows of brick blocks, lower on the west so the low sun reaches the pod
rowW = [(-17, -64, 12, 16, 4), (-18, -45, 13, 16, 3), (-17, -25, 12, 17, 4), (-17, -6, 12, 13, 3), (-17.5, 9, 12, 14, 2), (-17, 25, 12, 15, 3), (-18, 42, 13, 15, 2), (-17, 59, 12, 16, 4),
        (-18, 78, 13, 18, 3), (-18, 99, 13, 18, 5)]
rowE = [(18, -66, 13, 16, 3), (17, -47, 12, 16, 5), (17.5, -27, 12, 17, 3), (17, -8, 12, 14, 4), (17.5, 8, 12, 14, 3), (17, 25, 12, 16, 5), (18, 43, 13, 15, 3), (17, 60, 12, 16, 4),
        (18, 79, 13, 18, 5), (18, 100, 13, 18, 4)]
RUIN = {"W4": (1, -1, 5.0), "E5": (-1, 1, 7.5), "W7": (1, 1, 6.5), "E7": (-1, -1, 5.5), "E1": (-1, 1, 6.0), "W0": (1, 1, 5.0)}  # corner x, corner y, radius
for i, (x, y, w, d, fl) in enumerate(rowW):
    K.building(f"W{i}", x, y, w, d, fl, rng, yaw=rng.uniform(-0.02, 0.02), tone=rng.uniform(-0.2, 0.15),
               faces="SNE", lit=0.0, ruin=RUIN.get(f"W{i}"))
for i, (x, y, w, d, fl) in enumerate(rowE):
    K.building(f"E{i}", x, y, w, d, fl, rng, yaw=rng.uniform(-0.02, 0.02), tone=rng.uniform(-0.2, 0.15),
               faces="SNW", lit=0.0, ruin=RUIN.get(f"E{i}"))
# awnings as cloth on the street side of two east blocks (faces west)
am = K.Mesh()
am.box((1.5, 4.0, 0.04), (17.5 - 6 - 0.7, 8, 2.95), K.m_cloth("#6f8f84", "awn_teal"), rot=(0, math.radians(-20), 0))
am.box((1.5, 3.6, 0.04), (-17.5 + 6 + 0.7, 10, 2.95), K.m_cloth("#7a5a48", "awn_brown"), rot=(0, math.radians(20), 0))
am.to_object("Awnings")

# far town in the haze: plain blocks, a few towers
fm = K.Mesh()
fb = K.m_farblock()
for _ in range(150):
    x = rng.uniform(-300, 300); y = rng.uniform(-260, 420)
    if (abs(x) < 45 and y > 0) or (abs(x) < 50 and -110 < y < 135):
        continue
    hgt = rng.uniform(7, 20)
    fm.box((rng.uniform(9, 20), rng.uniform(9, 20), hgt), (x, y, hgt / 2), fb, rot=(0, 0, rng.uniform(-0.1, 0.1)))
fm.to_object("FarTown")

# ---- the pod, nose-down in its berm, door toward the street
DOOR = math.radians(-68)
pod, (dx, dy) = K.pod(condition_soot=0.75)
door_yaw = DOOR - math.atan2(dy, dx)  # door faces south-east, toward the low camera
pod.rotation_euler = (math.radians(-9), math.radians(11), door_yaw)
pod.location = (POD[0], POD[1], -0.62)
ddx, ddy = math.cos(DOOR), math.sin(DOOR)
lx, ly = POD[0] + ddx * 3.3 + 0.5, POD[1] + ddy * 3.3
K.lumi((lx, ly, h1(lx, ly) + 0.06), yaw=DOOR + math.pi / 2, s=1.15)
# warm light spilling from the cabin onto the ground by the door
cab = bpy.data.lights.new("Cabin", "POINT"); cab.energy = 160.0; cab.color = K.srgb("#ffc98a")[:3]; cab.shadow_soft_size = 0.3
co = bpy.data.objects.new("Cabin", cab); bpy.context.scene.collection.objects.link(co)
co.location = (POD[0] + ddx * 1.5, POD[1] + ddy * 1.5, 1.3)

# ---- trash: heaps of things you can name, clear ground between them
P = K.make_props(rng)


def keep_clear(x, y):
    ax, ay = FUR_A; bx, by = POD
    vx, vy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy)))
    d = math.hypot(x - (ax + t * vx), y - (ay + t * vy))
    if d < 1.5 and t > 0.12:
        return True
    for c in CAMS.values():  # nothing in a lens
        cx, cy = c["loc"][0], c["loc"][1]
        if math.hypot(x - cx, y - cy) < 2.4:
            return True
    lx0, ly0 = CAMS["low"]["loc"][0], CAMS["low"]["loc"][1]
    vx, vy = POD[0] - lx0, POD[1] - ly0
    t = max(0.0, min(1.0, ((x - lx0) * vx + (y - ly0) * vy) / (vx * vx + vy * vy)))
    if math.hypot(x - (lx0 + t * vx), y - (ly0 + t * vy)) < 1.5:
        return True
    return math.hypot(x - POD[0], y - POD[1]) < 2.6 or abs(x) > 11.2


W_HEAP = {"crt": 2.5, "tower": 2, "box": 2.5, "box2": 2, "carton": 3, "bag": 2.5, "tyre": 1.5, "drum": 0.3, "fridge": 0.15,
          "washer": 0.25, "crate_b": 0.8, "crate_r": 0.6, "plank": 1.5, "bottle": 2, "can": 2, "keyboard": 1}
spots = []
for (cx, cy, rx, ry, h) in MOUNDS:
    spots.append((cx, cy, max(rx, ry) * 1.15, int(26 * h + 10)))
K.scatter(P, rng, h1, spots, W_HEAP, sink=0.05, avoid=keep_clear)
LITTER = {"sheet_card": 4, "sheet_pale": 3, "sheet_grey": 3, "sheet_blue": 0.6, "bottle": 2, "can": 2, "carton": 1, "bag": 1.5,
          "keyboard": 0.5, "plank": 0.8, "tyre": 0.3}
K.scatter(P, rng, h1, [(cx, cy, max(rx, ry) * 1.35, int(110 * h)) for (cx, cy, rx, ry, h) in MOUNDS], LITTER, sink=0.01,
          avoid=keep_clear)
# what the pod threw aside along its track, and small litter near the cameras
side = []
for k in range(9):
    t = 0.15 + 0.1 * k
    px = FUR_A[0] + (POD[0] - FUR_A[0]) * t; py = FUR_A[1] + (POD[1] - FUR_A[1]) * t
    for s in (-1, 1):
        side.append((px + s * 2.9, py - s * 0.8, 1.1, 3))
K.scatter(P, rng, h1, side, {"carton": 2, "box": 1, "bag": 2, "plank": 2, "bottle": 3, "can": 3, "crt": 1, "keyboard": 1,
                             "tower": 1}, sink=0.03, avoid=keep_clear)
K.scatter(P, rng, h1, [(6.5, 13, 2.2, 22), (-1, 9, 2.0, 16), (8.5, 4, 2.6, 24), (0.5, -11, 3.5, 30), (-6, 20, 2.0, 16),
                       (7, 30, 2.5, 20), (-4, 33, 2.0, 14)],
          {"bottle": 3, "can": 3, "carton": 1.5, "crt": 1.2, "keyboard": 1, "box2": 1, "tower": 1, "crate_b": 0.6,
           "tyre": 0.6, "bag": 1}, sink=0.02, avoid=keep_clear)

# pavements with kerbs, and what is left of the centre line
pv = K.Mesh()
slab = K.m_concrete("#8c7671", "pavement", 0.6)
for sx in (-1, 1):
    pv.box((2.9, 200, 0.16), (sx * 9.75, 10, 0.07), slab)
paint = K.m_plain("roadpaint", "#a89e8a", 0.8, 0.0, 0.9)
for k in range(-4, 16):
    y = k * 7.0
    if not keep_clear(0.0, y) and h1(0.0, y) < 0.08 and rng.random() < 0.8:
        pv.box((0.13, 2.6, 0.006), (0.0, y, 0.002), paint)
pv.to_object("Street", 0.01)
K.scatter(P, rng, h1, [(0, 30, 11, 60), (0, 0, 11, 50), (0, 65, 11, 40), (0, -30, 11, 50), (0, -55, 11, 40)],
          {"bottle": 3, "can": 3, "carton": 1, "keyboard": 0.6, "plank": 0.6, "bag": 0.5}, sink=0.01, avoid=keep_clear)

# street furniture: old lamp posts, most dark and leaning, one still lit
K.lamp_post(-8.6, 6, lean=(0.05, -0.12), on=False)
K.lamp_post(9.4, 14.5, lean=(-0.04, 0.06), on=False)
K.lamp_post(-8.8, 36, lean=(0.1, 0.02), on=False)
K.lamp_post(9.2, 46, lean=(0.0, 0.16), on=False)

os.makedirs(OUT, exist_ok=True)
for name in OPT["shots"].split(","):
    c = CAMS[name]
    K.camera(c["loc"], c["look"], c["lens"], c.get("dof"), c.get("fstop", 4.0))
    K.render(os.path.join(OUT, f"crash_town_{name}.jpg"))
