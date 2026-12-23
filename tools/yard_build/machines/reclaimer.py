"""Anvil's bucket-wheel reclaimer (planet/planets/anvil/anvil_hubs.gd, AnvilHubs.bucket_wheel), the
machine that eats the ore piles at Ore Dock and Bucket Bend. It shares its wheel, belts and railings
with Ochre's excavator (excavator.py), at two fifths of the size.

Its frame: origin on the ground under the turntable, +X along the boom, the crawlers along X at
z +-2.4. The boom is its own part, hinged at (1.0, 5.8, 0): 16 m along local +X, pitched by the game,
with the wheel's axle at (16.6, 0, -1.3) of it. The mast's head is at (-1.5, 12.8, 0) and the
counterweight round (-9.6, 6.1, 0); the game runs the boom's stays from the one to the other.

Parts: `Base`, `Boom` and `Wheel`, each clean and as `...Ruin`.
"""
import math

from kit import *  # noqa: F401,F403
from machines import excavator as ex
from machines.haul_truck import _hollow

NAME = "reclaimer"
OLIVE = "8b9440"
OLIVE_D = "69702f"
S = 0.4  # the excavator's parts at this size


def _look(ruin: bool) -> dict:
    m = ex._look("ruin" if ruin else "clean")
    if ruin:
        tint = mix(OLIVE, "a98a5c", 0.4)
        m.update(body="rusty:" + tint, body2="rusty:" + shade(tint, 0.86), trim="rusty:" + mix(OLIVE_D, "8a6a48", 0.4), rail="rusty:" + mix(OLIVE_D, "8a6a48", 0.3))
    else:
        m.update(body="worn:" + OLIVE, body2="worn:" + shade(OLIVE, 0.86), trim="worn:" + OLIVE_D, rail="paint:c9a02c", track="worn:" + shade(STEEL_D, 1.1))
    return m


def _lattice(k: Kit, a, b, h0: float, h1: float, w0: float, w1: float, bays: int, m: dict, r=0.075) -> None:
    """A four-chord lattice from a to b: half-heights h0 to h1, half-widths w0 to w1."""
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    up = np.array([-d[1], d[0], 0.0])
    side = np.array([0.0, 0.0, 1.0])

    def at(t, sy, sz):
        return a + (b - a) * t + up * sy * (h0 + (h1 - h0) * t) + side * sz * (w0 + (w1 - w0) * t)
    for sy in (-1, 1):
        for sz in (-1, 1):
            k.tube([at(0, sy, sz), at(1, sy, sz)], r, m["body"], seg=6, keep=True)
    for i in range(bays + 1):
        t = i / bays
        for sz in (-1, 1):
            k.tube([at(t, -1, sz), at(t, 1, sz)], r * 0.55, m["trim"], seg=5, keep=1)
            if i < bays:
                s = 1 if i % 2 else -1
                k.tube([at(t, -s, sz), at((i + 1) / bays, s, sz)], r * 0.55, m["trim"], seg=5, keep=True)
        for sy in (-1, 1):
            k.tube([at(t, sy, -1), at(t, sy, 1)], r * 0.55, m["trim"], seg=5, keep=1)
            if i < bays:
                s = 1 if i % 2 else -1
                k.tube([at(t, sy, -s), at((i + 1) / bays, sy, s)], r * 0.45, m["trim"], seg=5, keep=False)


def _base(k: Kit, m: dict, ruin: bool) -> None:
    for s in (-1, 1):  # the crawlers, turned to run along X
        k.push((0, 0, s * 2.4), (0, 90, 0), 0.36)
        ex._crawler(k, m, 0.0)
        k.pop()
    for x in (-1.7, 1.7):
        k.box((0.85, 0.60, 5.2), (x, 1.55, 0), m["frame"], bevel=0.03, keep=True)
        for s in (-1, 1):
            k.box((0.95, 0.42, 0.80), (x, 1.20, s * 2.4), m["cast"], bevel=0.04, keep=1)
    k.box((4.6, 0.55, 2.6), (0, 1.75, 0), m["frame"], bevel=0.04, keep=True)
    k.cyl(2.25, 0.36, (0, 2.16, 0), m["frame"], bevel=0.03, seg=32, keep=True)
    k.cyl(2.45, 0.20, (0, 2.42, 0), m["cast"], bevel=0.02, seg=36, keep=True)
    k.cyl(2.30, 0.34, (0, 2.68, 0), m["trim"], bevel=0.03, seg=36, keep=True)
    n = 48 if k.near else 0
    for i in range(n):
        a = math.tau * i / n
        k.box((0.12, 0.17, 0.14), (math.cos(a) * 2.49, 2.42, math.sin(a) * 2.49), m["cast"], (0, -math.degrees(a), 0), bevel=0, keep=True)
    # The slewing deck and its walkway.
    k.box((7.0, 0.24, 4.4), (-0.7, 2.98, 0), m["frame"], bevel=0.03, keep=True)
    for i in range(7):
        for s in (-1, 1):
            k.box((0.98, 0.05, 0.86), (-3.7 + i * 1.0, 3.12, s * 2.35), m["deck"], bevel=0, keep=True)
    for s in (-1, 1):
        ex._rail(k, (-4.2, 3.14, s * 2.74), (2.75, 3.14, s * 2.74), m, 1.4, 1.0)
        for i in range(4):
            k.prism([(0, 0), (0.75, 0), (0.75, -0.08), (0.05, -0.45), (0, -0.45)], 0.07, (-3.2 + i * 1.7, 3.08, s * 2.0), m["frame"], (0, -90 * s, 0), keep=False)
    # The machine house: plated walls, louvres, a door, windows, plant on the roof.
    hx, w, d, y0, y1 = -1.15, 4.7, 3.7, 3.12, 6.12
    k.box((w - 0.2, y1 - y0 - 0.05, d - 0.2), (hx, (y0 + y1) / 2, 0), "rubber:0c0d0e", bevel=0, keep=True)
    _hollow(k)
    for s in (-1, 1):
        k.push((hx, 0, s * (d / 2 - 0.04)), (0, 0 if s > 0 else 180, 0), 0.62)
        ex._wall(k, m, w / 0.62, y0 / 0.62, [(1.55 / 0.62, m["body2"]), (1.45 / 0.62, m["body"])], 1, ((1, 1),) if ruin and s > 0 else ())
        for x in (-2.6, 2.55):
            k.vent(1.35, 1.25, (x, (y0 + 0.85) / 0.62, 0.05), m["trim"], slats=7, depth=0.12)
        for x in (-2.6, -0.7, 2.6) if not (ruin and s > 0) else (2.6,):
            ex._window(k, m, x, (y0 + 2.25) / 0.62, 1.1, 0.95, ruin)
        k.pop()
        k.box((0.78, 1.75, 0.05), (hx + 0.35, y0 + 0.92, s * (d / 2 + 0.02)), m["trim"], bevel=0.015, keep=True)
        k.box((0.66, 1.63, 0.04), (hx + 0.35, y0 + 0.88, s * (d / 2 + 0.045)), m["body"], bevel=0.01, keep=1, fit=True)
    for s in (-1, 1):
        k.push((hx + s * (w / 2 - 0.04), 0, 0), (0, 90 * s, 0), 0.62)
        ex._wall(k, m, d / 0.62, y0 / 0.62, [(1.55 / 0.62, m["body2"]), (1.45 / 0.62, m["body"])], 2)
        k.pop()
    k.box((w + 0.35, 0.14, d + 0.35), (hx, y1 + 0.02, 0), m["deck"], bevel=0.03, keep=True)
    for s in (-1, 1):
        k.box((w + 0.4, 0.20, 0.10), (hx, y1 + 0.05, s * (d / 2 + 0.18)), m["trim"], bevel=0.02, keep=1)
    k.box((1.3, 0.62, 1.0), (-2.6, y1 + 0.40, 0.75), m["cast"], bevel=0.04, keep=True, fit=True)
    k.cyl(0.36, 0.08, (-2.6, y1 + 0.74, 0.75), m["trim"], bevel=0.01, seg=18, keep=1)
    for z in (-0.55, -1.05):
        k.cyl(0.13, 1.35, (-2.95, y1 + 0.75, z), "rust:" + mix(RUST, GRAPHITE, 0.6), bevel=0.01, seg=12, keep=True)
        k.cyl(0.18, 0.75, (-2.95, y1 + 0.50, z), m["cast"], bevel=0.012, seg=14, keep=1)
    # The boom's hinge, and the driver's cab hung beside it.
    for z in (-0.92, 0.92):
        k.prism([(-0.55, -1.2), (0.55, -1.2), (0.32, 0.30), (0.0, 0.42), (-0.32, 0.30)], 0.16, (1.35, 5.65, z), m["frame"], keep=True)
    k.cyl(0.17, 2.2, (1.0, 5.8, 0), m["bright"], (90, 0, 0), bevel=0.02, seg=14, keep=True)
    cx, cy, cz = 2.15, 4.15, 1.72
    k.box((1.55, 0.72, 1.30), (cx, cy - 0.55, cz), m["body"], bevel=0.04, keep=True, fit=True)
    k.box((1.45, 1.05, 1.20), (cx, cy + 0.30, cz), "rubber:0a0c0e", bevel=0, keep=True)
    _hollow(k)
    for x in (-0.72, 0.72):
        for z in (-0.59, 0.59):
            k.box((0.10, 1.10, 0.10), (cx + x, cy + 0.32, cz + z), m["trim"], bevel=0.015, keep=True)
    if not ruin:
        k.box((0.02, 0.98, 1.05), (cx + 0.745, cy + 0.30, cz), m["glass"], bevel=0, keep=True)
    k.box((1.30, 0.98, 0.02), (cx, cy + 0.30, cz + 0.615), m["glass"], bevel=0, keep=True)
    k.box((1.85, 0.11, 1.50), (cx + 0.10, cy + 0.90, cz), m["body"], bevel=0.03, keep=True)
    for z in (-0.4, 0.4):
        k.box((0.09, 0.14, 0.22), (cx + 0.98, cy + 0.78, cz + z), m["cast"], bevel=0.02, keep=1)
        k.lamp((0.015, 0.10, 0.17), (cx + 1.03, cy + 0.78, cz + z))
    # The mast, its stays to the counterweight, the lattice that carries the ballast.
    head = np.array([-1.5, 12.8, 0.0])
    for z in (-1, 1):
        k.tube([(0.35, 6.1, z * 1.35), head + (0, 0, z * 0.22)], 0.17, m["body"], seg=10, keep=True)
        k.tube([(-3.1, 6.1, z * 1.35), head + (0, 0, z * 0.22)], 0.13, m["body"], seg=10, keep=True)
        k.box((0.65, 0.20, 0.50), (0.35, 6.24, z * 1.35), m["frame"], bevel=0.03, keep=1)
        k.box((0.65, 0.20, 0.50), (-3.1, 6.24, z * 1.35), m["frame"], bevel=0.03, keep=1)
        k.tube([head + (-0.2, 0.1, z * 0.30), (-9.2, 7.5, z * 0.75)], 0.035, m["cast"], seg=6, keep=True)
    for t in (0.35, 0.68):
        a = np.array([0.35, 6.1, 0]) * (1 - t) + head * t
        c = np.array([-3.1, 6.1, 0]) * (1 - t) + head * t
        wz = 1.35 * (1 - t) + 0.22 * t
        k.tube([a + (0, 0, -wz), a + (0, 0, wz)], 0.07, m["trim"], seg=6, keep=1)
        for z in (-1, 1):
            k.tube([a + (0, 0, z * wz), c + (0, 0, z * wz)], 0.07, m["trim"], seg=6, keep=1)
    k.push(tuple(head), (90, 0, 0))
    k.cyl(0.48, 0.16, (0, 0, 0), m["cast"], bevel=0.02, seg=20, keep=True)
    k.cyl(0.14, 0.85, (0, 0, 0), m["bright"], bevel=0.01, seg=10, keep=1)
    k.pop()
    _lattice(k, (-3.4, 5.1, 0), (-10.6, 5.9, 0), 0.55, 0.45, 1.0, 0.95, 6, m)
    for i in range(3):
        for j in range(2):
            k.box((0.88, 1.18, 2.3), (-10.5 + i * 0.90, 5.52 + j * 1.20, 0), "concrete:" + ("9c948a" if (i + j) % 2 else "8a837a"), bevel=0.04, keep=True)
    for x in (-10.98, -8.22):
        for z in (-1, 1):
            k.box((0.14, 2.6, 0.14), (x, 6.1, z * 1.20), m["trim"], bevel=0.02, keep=True)
    for y in (4.88, 7.32):
        for z in (-1, 1):
            k.box((2.95, 0.14, 0.14), (-9.6, y, z * 1.20), m["trim"], bevel=0.02, keep=True)
    # A ladder from the ground to the deck.
    for z in (-0.24, 0.24):
        k.tube([(-4.32, 0.3, 1.5 + z), (-4.32, 4.1, 1.5 + z)], 0.028, m["rail"], seg=6, keep=1)
    for i in range(9):
        k.box((0.04, 0.03, 0.48), (-4.32, 0.5 + i * 0.32, 1.5), m["bright"], bevel=0, keep=False)


def _boom(k: Kit, m: dict, ruin: bool) -> None:
    _lattice(k, (0, 0, 0), (15.6, 0, 0), 0.72, 0.44, 0.78, 0.50, 11, m)
    # The belt on its idlers, a hood over the wheel's end, the wheel's gearbox and motor.
    if not ruin:
        k.box((15.4, 0.05, 0.86), (7.9, 0.14, 0), "rubber:" + RUBBER, bevel=0, keep=True)
    else:
        k.box((8.6, 0.05, 0.86), (4.3, 0.14, 0), "rubber:" + RUBBER, bevel=0, keep=True)
        k.tube([(8.6, 0.12, 0.1), (9.0, -0.2, 0.1), (9.15, -1.5, 0.15)], 0.05, "rubber:" + RUBBER, seg=5, keep=1)
    for i in range(12):
        k.cyl(0.075, 0.95, (0.7 + i * 1.32, 0.06, 0), m["bright"], (90, 0, 0), bevel=0, seg=8, keep=1)
    k.box((1.5, 1.15, 0.95), (15.7, 0.0, 0.05), m["body"], bevel=0.06, keep=True, fit=True)
    k.cyl(0.42, 0.75, (16.6, 0, -0.35), m["cast"], (90, 0, 0), bevel=0.04, seg=20, keep=True)
    k.cyl(0.26, 1.0, (15.75, 0.05, 1.0), m["trim"], (90, 0, 0), bevel=0.03, seg=16, keep=True)
    k.cyl(0.30, 0.08, (15.75, 0.05, 1.5), m["cast"], (90, 0, 0), bevel=0.01, seg=16, keep=1)
    k.prism([(-0.2, -0.5), (1.4, -0.35), (1.4, 0.35), (-0.2, 0.5)], 0.10, (15.4, 0.0, -0.48), m["frame"], keep=True)
    # The walkway along one side.
    for i in range(12):
        k.box((1.18, 0.04, 0.62), (0.9 + i * 1.2, -0.42, 1.10), m["deck"], bevel=0, keep=True)
    for s in (0.80, 1.40):
        k.box((14.4, 0.09, 0.05), (7.5, -0.46, s), m["frame"], bevel=0, keep=1)
    ex._rail(k, (0.4, -0.40, 1.40), (14.6, -0.40, 1.40), m, 1.5, 0.95)
    for i in range(4):  # lugs for the stays
        k.box((0.30, 0.34, 0.10), (8.8 if i < 2 else 15.0, 0.80 if i < 2 else 0.66, 0.5 if i % 2 else -0.5), m["cast"], bevel=0.02, keep=1)


def build(k: Kit) -> None:
    for tail, ruin in (("", False), ("Ruin", True)):
        m = _look(ruin)
        k.part("Base" + tail)
        _base(k, m, ruin)
        k.part("Boom" + tail)
        _boom(k, m, ruin)
        k.part("Wheel" + tail)
        k.push(scale=S)
        ex._wheel_into(k, m)
        k.pop()
