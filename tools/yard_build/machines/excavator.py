"""Ochre's giant bucket-wheel excavator (planet/planets/ochre/excavator.gd): the body and the wheel.

The lattice booms and the mast run between points the game works out, so the game still draws them;
this models what stands still, in the machine's own frame (origin on the ground under the turntable,
+X along the boom, the crawlers along Z), and the wheel round its own axle (local Z, 9 m to the rim).

What the game relies on and this keeps: the house walls at z +-5.28 at most (decals lie on them) and
its roof at 15.1; the cab at (6.6, 12.2, 5.8); the upper house's roof at 18.1, where the mast's legs
stand; the counterweight's block round (-32, 15.5, 0); buckets that reach 2.25 m past the rim.

Parts: `Body`, `BodyFuture`, `BodyRuin`, `Wheel`, `WheelFuture`, `WheelRuin` (four buckets lost).
"""
import math

from kit import *  # noqa: F401,F403
from machines.haul_truck import YELLOW, YELLOW_D, _hollow

NAME = "excavator"
R = 9.0


def _look(style: str) -> dict:
    if style == "ruin":
        sand = mix(YELLOW, "c9a56a", 0.4)
        return {"body": "rusty:" + sand, "body2": "rusty:" + shade(sand, 0.86), "trim": "rusty:" + mix(YELLOW_D, "a98a5c", 0.4), "frame": "rust:" + mix(RUST, GRAPHITE, 0.4), "cast": "rust:" + mix(RUST, STEEL_D, 0.55),
            "deck": "rust:" + mix(RUST, STEEL_M, 0.4), "rail": "rusty:" + mix(YELLOW_D, "a98a5c", 0.4), "track": "rust:" + mix(RUST, "6f5a48", 0.6), "bright": "rust:" + mix(RUST, STEEL_M, 0.55), "glass": "steel:1c2226", "bucket": "rusty:" + mix(YELLOW_D, "a98a5c", 0.4), "ruin": True}
    if style == "future":
        return {"body": "paint:e6decd", "body2": "paint:d6cdb9", "trim": "paint:" + TEAL, "frame": "paint:" + STEEL_D, "cast": "worn:" + STEEL_M,
            "deck": "tread:" + STEEL, "rail": "paint:" + TEAL, "track": "worn:" + STEEL_D, "bright": "steel:" + STEEL, "glass": "steel:2b3d47", "bucket": "paint:d6cdb9", "ruin": False}
    return {"body": "worn:" + YELLOW, "body2": "worn:" + shade(YELLOW, 0.88), "trim": "worn:" + YELLOW_D, "frame": "worn:" + shade(GRAPHITE, 1.2), "cast": "worn:" + STEEL_D,
        "deck": "tread:" + STEEL_M, "rail": "paint:" + YELLOW_D, "track": "worn:" + shade(STEEL_D, 0.85), "bright": "steel:" + STEEL, "glass": "steel:26343c", "bucket": "worn:" + STEEL_D, "ruin": False}


def _rail(k: Kit, a, b, m: dict, step=1.9, h=1.1) -> None:
    """A handrail from a to b (on the deck): posts, a top and a middle bar, a kick plate."""
    a, b = np.array(a, float), np.array(b, float)
    ln = float(np.linalg.norm(b - a))
    n = max(1, round(ln / step))
    up = np.array([0, h, 0])
    k.tube([a + up, b + up], 0.04, m["rail"], seg=6, keep=True)
    k.tube([a + up * 0.52, b + up * 0.52], 0.03, m["rail"], seg=6, keep=1)
    for i in range(n + 1):
        q = a + (b - a) * i / n
        k.tube([q, q + up], 0.035, m["rail"], seg=6, keep=1)
    if abs(a[1] - b[1]) < 0.01:
        d = b - a
        k.box((ln, 0.14, 0.02), (a + b) / 2 + np.array([0, 0.09, 0]), m["rail"], (0, -math.degrees(math.atan2(d[2], d[0])), 0), bevel=0, keep=1)


# --- Crawlers and turntable ------------------------------------------------------------------------

def _crawler(k: Kit, m: dict, x: float) -> None:
    cz, cy, r = 8.7, 1.72, 1.50
    # The belt: shoes laid round the two end wheels, each with a raised bar.
    straight, arc = 2 * cz, math.pi * r
    total = 2 * (straight + arc)
    n = 72 if not k.far else 30
    for i in range(n):
        s = (i + 0.5) / n * total
        if s < straight:
            z, y, a = -cz + s, cy + r, 0.0
        elif s < straight + arc:
            t = (s - straight) / r
            z, y, a = cz + math.sin(t) * r, cy + math.cos(t) * r, t
        elif s < 2 * straight + arc:
            z, y, a = cz - (s - straight - arc), cy - r, math.pi
        else:
            t = (s - 2 * straight - arc) / r
            z, y, a = -cz - math.sin(t) * r, cy - math.cos(t) * r, math.pi + t
        k.push((x, y, z), (math.degrees(a), 0, 0))
        k.box((3.7, 0.16, total / n - (0.07 if not k.far else 0.0)), (0, 0.02, 0), m["track"], bevel=0.02, keep=True)
        if not k.far:
            k.box((3.7, 0.14, 0.13), (0, 0.15, 0.16), m["track"], bevel=0, keep=True)
        if k.near:
            for sx in (-0.9, 0.9):
                k.box((0.30, 0.20, 0.34), (sx, -0.15, 0), m["cast"], bevel=0, keep=True)
        k.pop()
    for sz in (-1, 1):  # drive and idler wheels, spoked faces with a bolt ring
        k.cyl(1.40, 2.9, (x, cy, sz * cz), m["cast"], (0, 0, 90), bevel=0.04, seg=26, keep=True)
        for sx in (-1, 1):
            k.push((x + sx * 1.46, cy, sz * cz), (0, 0, -90 * sx))
            k.lathe([(1.28, 0.0), (1.28, 0.10), (1.10, 0.12), (1.05, 0.03), (0.55, 0.03), (0.52, 0.22), (0.34, 0.26), (0.0, 0.26)], mat=m["trim"], seg=26, keep=True)
            if k.near:
                for i in range(8):
                    a = math.tau * i / 8
                    k.box((0.52, 0.07, 0.15), (math.cos(a) * 0.80, 0.07, math.sin(a) * 0.80), m["trim"], (0, -math.degrees(a), 0), bevel=0.02, keep=True)
                    k.cyl(0.045, 0.05, (math.cos(a + 0.39) * 0.42, 0.26, math.sin(a + 0.39) * 0.42), m["bright"], bevel=0, seg=6, keep=True)
            k.pop()
    # The side frame between them, the road wheels on their rocking beams, return rollers on top.
    for sx in (-1, 1):
        poly = [(-7.0, 1.55), (-5.6, 1.25), (5.6, 1.25), (7.0, 1.55), (6.6, 2.55), (3.2, 2.95), (-3.2, 2.95), (-6.6, 2.55)]
        k.prism([(-z, y) for z, y in reversed(poly)], 0.16, (x + sx * 1.22, 0, 0), m["body"], (0, 90, 0), keep=True, fit=True)
        for z in (-4.4, -1.5, 1.5, 4.4):
            k.box((0.10, 1.15, 0.24), (x + sx * 1.34, 2.05, z), m["trim"], bevel=0.02, keep=1)
        for i in range(8):
            z = -6.3 + i * 1.8
            k.cyl(0.52, 0.34, (x + sx * 1.02, 0.86, z), m["cast"], (0, 0, 90), bevel=0.04, seg=16, keep=True)
            k.cyl(0.22, 0.14, (x + sx * 1.24, 0.86, z), m["bright"], (0, 0, 90), bevel=0.02, seg=10, keep=1)
        for i in range(4):
            z = -5.4 + i * 3.6
            k.prism([(-1.15, -0.10), (1.15, -0.10), (1.05, 0.12), (0.25, 0.42), (-0.25, 0.42), (-1.05, 0.12)], 0.12, (x + sx * 1.40, 0.90, z), m["trim"], (0, 90, 0), keep=1)
    k.box((2.2, 0.9, 13.0), (x, 2.05, 0), m["frame"], bevel=0.05, keep=True)
    if not k.far:
        for z in (-4.5, 0.0, 4.5):
            k.cyl(0.20, 2.6, (x, 2.98, z), m["cast"], (0, 0, 90), bevel=0.02, seg=10, keep=1)


def _undercarriage(k: Kit, m: dict) -> None:
    for x in (-4.6, 4.6):
        _crawler(k, m, x)
    # The cross frame: two deep girders with web stiffeners over the tracks, a ring beam on top.
    for z in (-3.6, 3.6):
        k.box((13.4, 1.30, 1.5), (0, 4.0, z), m["frame"], bevel=0.04, keep=True)
        for x in range(-6, 7, 2):
            for s in (-1, 1):
                k.box((0.12, 1.1, 0.16), (x, 4.0, z + s * 0.80), m["cast"], bevel=0, keep=1)
        for s in (-1, 1):  # the pads that carry it on the crawler beams
            k.box((2.6, 0.9, 1.9), (s * 4.6, 3.05, z), m["cast"], bevel=0.06, keep=1)
    for x in (-5.2, 5.2):
        k.box((1.4, 1.2, 6.0), (x, 4.0, 0), m["frame"], bevel=0.04, keep=True)
    k.cyl(5.9, 0.65, (0, 4.75, 0), m["frame"], bevel=0.05, seg=40, keep=True)
    k.cyl(6.35, 0.30, (0, 5.16, 0), m["cast"], bevel=0.03, seg=44, keep=True)
    k.cyl(6.05, 0.55, (0, 5.60, 0), m["trim"], bevel=0.04, seg=44, keep=True)
    if not k.far:  # the slewing ring's teeth and the bolts above it
        n = 72 if k.near else 36
        for i in range(n):
            a = math.tau * i / n
            k.box((0.22, 0.26, 0.26), (math.cos(a) * 6.42, 5.16, math.sin(a) * 6.42), m["cast"], (0, -math.degrees(a), 0), bevel=0, keep=1)
            if k.near:
                k.box((0.05, 0.12, 0.12), (math.cos(a) * 6.07, 5.62, math.sin(a) * 6.07), m["bright"], (0, -math.degrees(a), 0), bevel=0, keep=True)
        for a in (0.9, 2.3, 4.1, 5.3):  # slew motors
            k.cyl(0.42, 0.9, (math.cos(a) * 6.75, 5.2, math.sin(a) * 6.75), m["trim"], bevel=0.05, seg=14, keep=1)


# --- The house ------------------------------------------------------------------------------------------

def _wall(k: Kit, m: dict, w: float, y0: float, rows, seed: int, skip=()) -> None:
    """A plated wall facing local +Z, `w` wide and centred: panels in rows, posts over the seams."""
    n = max(1, round(w / 2.15))
    pw = w / n
    for r, (h, mat) in enumerate(rows):
        for i in range(n):
            if (r, i) in skip:
                continue
            x = -w / 2 + pw * (i + 0.5)
            k.box((pw - 0.03, h - 0.03, 0.12), (x, y0 + h / 2, -0.06), mat, bevel=0.015, keep=True, fit=True)
        y0 += h
        k.box((w, 0.16, 0.08), (0, y0 - 0.02, 0.0), m["trim"], bevel=0.015, keep=1)
    top = y0
    total = sum(h for h, _ in rows)
    for i in range(n + 1):
        k.box((0.18, total, 0.10), (-w / 2 + pw * i, top - total / 2, 0.0), m["trim"], bevel=0.02, keep=True)


def _window(k: Kit, m: dict, x: float, y: float, w: float, h: float, broken: bool) -> None:
    k.box((w + 0.24, h + 0.24, 0.10), (x, y, 0.02), m["trim"], bevel=0.02, keep=True)
    k.box((w, h, 0.06), (x, y, 0.055), "rubber:090b0c" if broken else m["glass"], bevel=0, keep=True)
    k.box((0.05, h, 0.05), (x, y, 0.10), m["trim"], bevel=0, keep=1)
    k.box((w, 0.05, 0.05), (x, y + h * 0.18, 0.10), m["trim"], bevel=0, keep=1)
    k.box((w + 0.36, 0.05, 0.26), (x, y + h / 2 + 0.18, 0.14), m["trim"], (12, 0, 0), bevel=0, keep=1)


def _house(k: Kit, m: dict) -> None:
    body, body2, ruin = m["body"], m["body2"], m["ruin"]
    x0, x1, z1, y0, y1 = -9.0, 6.0, 5.25, 6.15, 15.10
    cx, w = (x0 + x1) / 2, x1 - x0
    k.box((w - 0.3, y1 - y0 - 0.1, 2 * z1 - 0.3), (cx, (y0 + y1) / 2, 0), "rubber:0c0d0e", bevel=0, keep=True)
    _hollow(k)
    k.box((w + 0.5, 0.34, 2 * z1 + 0.5), (cx, y0 - 0.12, 0), m["frame"], bevel=0.04, keep=True)
    rows = [(3.05, body2), (2.85, body), (3.05, body)]
    holes = {1: ((1, 2),), -1: ((2, 5), (0, 1))} if ruin else {1: (), -1: ()}  # plates fallen off the wreck
    for s in (-1, 1):
        k.push((cx, 0, s * z1 - s * 0.05), (0, 0 if s > 0 else 180, 0))
        _wall(k, m, w, y0, rows, 1, holes[s])
        for i in range(6):  # a band of windows high up
            x = -5.9 + i * 2.14
            if (s > 0 and i == 5) or (2, i) in holes[s]:
                continue
            _window(k, m, x + 0.55, 13.35, 1.25, 1.15, ruin and i % 3 != 1)
        k.pop()
    for sx, x in ((1, x1), (-1, x0)):
        k.push((x - sx * 0.05, 0, 0), (0, 90 * sx, 0))
        _wall(k, m, 2 * z1, y0, rows, 2)
        k.pop()
    if ruin:  # what held the lost plates
        for s, xs in ((1, (-3.6,)), (-1, (-2.4, 4.8))):
            for x in xs:
                k.box((2.1, 0.12, 0.12), (x, 10.4, s * 5.05), m["cast"], (0, 0, 24), bevel=0, keep=1)
    # Louvre banks for the motors, a loading door, service doors.
    for s, xs in ((1, (-6.9, -4.75, 3.85)), (-1, (-6.9, 1.70, 3.85))):
        for x in xs:
            k.vent(1.7, 1.9, (x, 7.75, s * 5.28), m["trim"], (0, 0 if s > 0 else 180, 0), slats=9, depth=0.14)
    for s in (-1, 1):
        k.box((1.15, 2.2, 0.08), (-0.45, 7.42, s * 5.27), m["trim"], bevel=0.02, keep=True)
        k.box((0.95, 2.0, 0.05), (-0.45, 7.36, s * 5.31), body2, bevel=0.015, keep=1, fit=True)
        k.handle(0.3, (-0.45 + 0.34, 7.3, s * 5.34), m["bright"], (0, 0 if s > 0 else 180, 0), stand=0.08, r=0.025)
    k.push((x1, 0, 0), (0, 90, 0))  # the front: the boom's hinge brackets and a big access panel
    for z in (-1.9, 1.9):
        k.prism([(-0.9, -1.6), (0.2, -1.6), (0.55, -0.4), (0.55, 0.4), (0.2, 1.6), (-0.9, 1.6)], 0.34, (z, 11.5, 0.0), m["frame"], (0, -90, 0), keep=True)
        k.cyl(0.38, 0.5, (z, 11.5, 0.28), m["bright"], (0, 0, 90), bevel=0.03, seg=16, keep=1)
    k.pop()
    # The roof: plates, a coaming, the cable winches, two coolers, hatches.
    for i in range(6):
        for z in (-2.63, 2.63):
            k.box((w / 6 - 0.03, 0.16, 5.2), (x0 + w / 6 * (i + 0.5), y1 + 0.02, z), m["deck"], bevel=0.01, keep=True)
    k.box((w + 0.2, 0.30, 0.16), (cx, y1 + 0.05, z1 + 0.02), m["trim"], bevel=0.03, keep=True)
    k.box((w + 0.2, 0.30, 0.16), (cx, y1 + 0.05, -z1 - 0.02), m["trim"], bevel=0.03, keep=True)
    for z in (-1.7, 1.7):
        k.push((3.6, y1 + 0.95, z), (90, 0, 0))
        k.cyl(0.62, 1.7, (0, 0, 0), m["bright"], bevel=0, seg=20, keep=True)
        for i in range(8 if k.near else 0):
            k.lathe([(0.63, -0.05), (0.69, 0.0), (0.63, 0.05)], (0, -0.72 + i * 0.205, 0), "steel:" + shade(STEEL_M, 0.7), seg=20, keep=True, caps=False)
        for y in (-0.92, 0.92):
            k.cyl(0.92, 0.12, (0, y, 0), m["trim"], bevel=0.02, seg=24, keep=True)
        k.pop()
        k.box((2.0, 0.22, 2.4), (3.6, y1 + 0.18, z), m["frame"], bevel=0.02, keep=1)
        k.box((0.9, 0.75, 0.8), (5.0, y1 + 0.5, z), m["cast"], bevel=0.05, keep=1)
    # The upper house.
    ux0, ux1, uz, uy = -7.25, 1.25, 3.75, 18.1
    ucx, uw = (ux0 + ux1) / 2, ux1 - ux0
    k.box((uw - 0.3, 2.9, 2 * uz - 0.3), (ucx, 16.6, 0), "rubber:0c0d0e", bevel=0, keep=True)
    _hollow(k)
    for s in (-1, 1):
        k.push((ucx, 0, s * (uz - 0.05)), (0, 0 if s > 0 else 180, 0))
        _wall(k, m, uw, 15.1, [(1.5, body2), (1.45, body)], 3)
        for i in range(3):
            k.vent(1.5, 0.95, (-2.12 + i * 2.12, 15.95, 0.05), m["trim"], slats=6, depth=0.12)
        k.pop()
    for sx, x in ((1, ux1), (-1, ux0)):
        k.push((x - sx * 0.05, 0, 0), (0, 90 * sx, 0))
        _wall(k, m, 2 * uz, 15.1, [(1.5, body2), (1.45, body)], 4)
        if sx > 0:
            _window(k, m, -1.1, 17.2, 1.5, 0.9, ruin)
            _window(k, m, 1.1, 17.2, 1.5, 0.9, False)
        k.pop()
    k.box((uw + 0.5, 0.20, 2 * uz + 0.5), (ucx, uy, 0), m["deck"], bevel=0.04, keep=True)
    for z in (-3.4, 3.4):  # the mast's feet
        for x in (-1.0, -6.5):
            k.box((1.6, 0.35, 1.4), (x, uy + 0.22, z), m["frame"], bevel=0.05, keep=True)
            if k.near:
                k.bolts((x, uy + 0.41, z), (0.62, 0, 0), (0, 0, 0.52), (0, 1, 0), r=0.07, mat=m["bright"])
    for i in range(3):  # exhaust stacks with heat shields and slanted ends
        x = -6.5 + i * 1.5
        k.cyl(0.40, 4.3, (x, 20.3, -1.7), "rust:" + mix(RUST, GRAPHITE, 0.6), bevel=0.02, seg=18, keep=True)
        k.cyl(0.52, 2.4, (x, 19.5, -1.7), m["cast"], bevel=0.03, seg=20, keep=True)
        for y in (18.7, 20.5):
            k.cyl(0.56, 0.10, (x, y, -1.7), m["trim"], bevel=0.015, seg=20, keep=1)
        k.cyl(0.47, 0.05, (x - 0.16, 22.62, -1.7), m["cast"], (0, 0, 30 + i * 9), bevel=0, seg=16, keep=1)
    k.box((2.4, 1.1, 1.8), (-3.6, uy + 0.65, 1.3), m["body2"], bevel=0.06, keep=True, fit=True)
    k.cyl(0.62, 0.12, (-3.6, uy + 1.25, 1.3), m["cast"], bevel=0.02, seg=20, keep=1)
    # Two pipe runs and a cable tray along the -Z wall.
    for y in (9.0, 9.55):
        k.tube([(5.4, y, -5.65), (-8.2, y, -5.65), (-8.2, 6.6 + (y - 9.0), -5.65)], 0.15, m["bright"], seg=10, bend=0.4, keep=True)
    for i in range(7):
        k.box((0.12, 0.95, 0.42), (-7.6 + i * 2.1, 9.25, -5.45), m["frame"], bevel=0, keep=1)


def _walks(k: Kit, m: dict) -> None:
    # Two galleries each side (at the house's floor and at its roof), on brackets, with handrails.
    for s in (-1, 1):
        for y, z, xa, xb in ((6.05, 6.0, -9.2, 6.2), (15.15, 5.95, -9.2, 6.2)):
            n = 6
            for i in range(n):
                k.box(((xb - xa) / n - 0.02, 0.10, 1.25), (xa + (xb - xa) / n * (i + 0.5), y, s * z), m["deck"], bevel=0, keep=True)
                k.prism([(0, 0), (1.2, 0), (1.2, -0.12), (0.1, -0.85), (0, -0.85)], 0.09, (xa + (xb - xa) / n * (i + 0.5), y - 0.05, s * 5.35), m["frame"], (0, -90 * s, 0), keep=1)
            if s > 0 and y < 10:
                _rail(k, (-0.9, y + 0.05, s * 6.58), (xb, y + 0.05, s * 6.58), m)
            else:
                _rail(k, (xa, y + 0.05, s * 6.58), (xb if s < 0 else 4.6, y + 0.05, s * 6.58), m)
    # The stair from the lower gallery to the ground, along the +Z side.
    a, b = np.array([-8.6, 6.0, 7.15]), np.array([-1.3, 0.25, 7.15])
    d = b - a
    ln = float(np.linalg.norm(d))
    pitch = math.degrees(math.atan2(d[1], d[0]))
    for sz in (-0.52, 0.52):
        k.box((ln, 0.30, 0.07), (a + b) / 2 + np.array([0, 0, sz]), m["frame"], (0, 0, pitch), bevel=0.01, keep=True)
        _rail(k, a + np.array([0, 0.1, sz]), b + np.array([0, 0.1, sz]), m, 1.6, 1.0)
    n = 22 if not k.far else 8
    for i in range(n):
        q = a + d * (i + 0.5) / n
        k.box((0.32, 0.05, 1.0), q + np.array([0, 0.05, 0]), m["deck"], bevel=0, keep=True)
    # A caged ladder from the roof gallery up the upper house.
    for z in (-0.28, 0.28):
        k.tube([(-7.55, 15.2, 2.2 + z), (-7.55, 19.1, 2.2 + z)], 0.035, m["rail"], seg=6, keep=1)
    for i in range(12):
        k.box((0.05, 0.04, 0.56), (-7.55, 15.5 + i * 0.3, 2.2), m["bright"], bevel=0, keep=False)
    _rail(k, (-7.4, 18.2, 3.9), (1.4, 18.2, 3.9), m, 2.2, 1.0)
    _rail(k, (-7.4, 18.2, -3.9), (1.4, 18.2, -3.9), m, 2.2, 1.0)


def _cab(k: Kit, m: dict) -> None:
    """The driver's cab, hung off the front corner: glazed on three sides, a visor, lamps under it."""
    ruin = m["ruin"]
    x0, x1, z0, z1, y0, y1 = 4.95, 8.30, 5.0, 7.45, 10.55, 13.75
    cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    k.box((w, 0.22, d), (cx, y0, cz), m["frame"], bevel=0.04, keep=True)
    k.box((w, 1.05, d), (cx, y0 + 0.62, cz), m["body"], bevel=0.05, keep=True, fit=True)
    k.box((w - 0.2, 1.9, d - 0.2), (cx, y0 + 2.05, cz), "rubber:0a0c0e", bevel=0, keep=True)
    _hollow(k)
    for x in (x0 + 0.1, cx, x1 - 0.1):
        for z in (z0 + 0.1, z1 - 0.1):
            if x == cx and z < cz:
                continue
            k.box((0.18, 1.95, 0.18), (x, y0 + 2.08, z), m["trim"], bevel=0.03, keep=True)
    k.box((0.16, 1.95, 0.14), (x1 - 0.1, y0 + 2.08, cz), m["trim"], bevel=0.02, keep=1)
    for x, ww in ((x0 + 0.86, 1.36), (x1 - 0.86, 1.36)):
        if not (ruin and x > cx):
            k.box((ww, 1.8, 0.03), (x, y0 + 2.08, z1 - 0.06), m["glass"], bevel=0, keep=True)
    for z in (cz - 0.55, cz + 0.55):
        if not (ruin and z < cz):
            k.box((0.03, 1.8, 0.95), (x1 - 0.06, y0 + 2.08, z), m["glass"], bevel=0, keep=True)
    k.box((w + 0.9, 0.20, d + 0.5), (cx + 0.25, y1 - 0.42 + 0.1, cz), m["body"], bevel=0.06, keep=True)
    k.box((1.3, 0.55, 1.1), (cx - 0.5, y1 + 0.05, cz), m["cast"], bevel=0.06, keep=1)
    for i in range(3):
        k.box((0.14, 0.24, 0.34), (x1 + 0.55, y0 + 2.80, z0 + 0.45 + i * 0.78), m["cast"], bevel=0.03, keep=1)
        k.lamp((0.02, 0.17, 0.27), (x1 + 0.63, y0 + 2.80, z0 + 0.45 + i * 0.78))
    k.prism([(0, 0), (2.6, 0), (2.6, -0.2), (0.2, -1.5), (0, -1.5)], 0.2, (5.6, y0 - 0.1, 5.1), m["frame"], (0, -90, 0), keep=True)
    k.prism([(0, 0), (2.6, 0), (2.6, -0.2), (0.2, -1.5), (0, -1.5)], 0.2, (7.5, y0 - 0.1, 5.1), m["frame"], (0, -90, 0), keep=1)
    k.box((2.6, 0.9, 0.25), (7.2, y0 - 0.5, 5.05), m["frame"], bevel=0.03, keep=True)
    # a small landing beside the door
    k.box((1.5, 0.08, 1.4), (4.2, y0 - 0.02, 6.1), m["deck"], bevel=0, keep=1)
    _rail(k, (3.5, y0, 6.75), (4.9, y0, 6.75), m, 0.7, 1.05)


def _counterweight(k: Kit, m: dict) -> None:
    """The ballast box at the end of the rear boom: a steel basket with cast slabs in it."""
    c = np.array([-32.0, 15.5, 0.0])
    for i in range(4):
        for j in range(3):
            k.box((1.55, 1.75, 6.0), c + np.array([-2.52 + i * 1.68, -1.95 + j * 1.95, 0]), "concrete:" + ("b9ab95" if (i + j) % 2 else "a89a85"), bevel=0.05, keep=True)
    for x in (-3.42, 0.0, 3.42):
        for s in (-1, 1):
            k.box((0.30, 6.3, 0.26), c + np.array([x, 0, s * 3.16]), m["trim"], bevel=0.03, keep=True)
        k.box((0.30, 0.30, 6.5), c + np.array([x, -3.12, 0]), m["frame"], bevel=0.03, keep=True)
        k.box((0.30, 0.30, 6.5), c + np.array([x, 3.05, 0]), m["trim"], bevel=0.03, keep=1)
    for y in (-3.1, 0.0, 3.05):
        for s in (-1, 1):
            k.box((7.1, 0.28, 0.24), c + np.array([0, y, s * 3.2]), m["trim"], bevel=0.03, keep=True)
    if not m["ruin"]:
        k.hazard((6.0, 0.7), c + np.array([-3.62, -2.5, 0]), (0, -90, 0), keep=True)
        k.hazard((6.0, 0.7), c + np.array([-3.62, 2.4, 0]), (0, -90, 0), keep=True)
    k.box((0.08, 5.2, 0.5), c + np.array([-3.6, 0, 2.7]), m["trim"], bevel=0, keep=1)


def _body(k: Kit, part: str, style: str) -> None:
    m = _look(style)
    k.part(part)
    _undercarriage(k, m)
    _house(k, m)
    _walks(k, m)
    _cab(k, m)
    _counterweight(k, m)


# --- The wheel --------------------------------------------------------------------------------------------

def _ring(k: Kit, r0: float, r1: float, h: float, z: float, mat: str, seg=64) -> None:
    k.lathe([(r0, -h / 2), (r1, -h / 2), (r1, h / 2), (r0, h / 2), (r0, -h / 2)], (0, 0, z), mat, (90, 0, 0), seg=seg if not k.far else 96, keep=True, caps=False)
    _hollow(k)


def _bucket(k: Kit, m: dict, bucket: str) -> None:
    """One bucket at the top of the wheel, cutting towards local -X: two cheeks, a curved back, teeth."""
    back = [(-1.38, 1.72), (-0.45, 1.70), (0.55, 1.34), (1.18, 0.66), (1.34, -0.25)]
    for s in (-1, 1):
        k.prism([(x, R + y) for x, y in [(-1.02, -0.25), (1.34, -0.25), (1.18, 0.66), (0.55, 1.34), (-0.45, 1.70), (-1.38, 1.72)]], 0.10, (0, 0, s * 1.48), bucket, keep=True, fit=True)
        k.box((0.16, 2.0, 0.14), (-1.17, R + 0.74, s * 1.49), m["trim"], (0, 0, 10), bevel=0.02, keep=1)
    for (xa, ya), (xb, yb) in zip(back, back[1:]):
        ln, a = math.hypot(xb - xa, yb - ya), math.degrees(math.atan2(yb - ya, xb - xa))
        k.box((ln + 0.06, 0.11, 2.96), ((xa + xb) / 2, R + (ya + yb) / 2, 0), bucket, (0, 0, a), bevel=0.01, keep=True)
    k.box((0.42, 0.17, 3.2), (-1.32, R + 1.76, 0), m["bright"], (0, 0, 8), bevel=0.03, keep=True)  # the cutting lip
    for i in range(5):
        k.prism([(-0.66, 0.26), (0.0, -0.10), (0.16, 0.12)], 0.20, (-1.46, R + 1.76, -1.3 + i * 0.65), m["bright"], keep=1)
    for z in (-0.75, 0.75):  # wear straps over the back
        k.box((1.0, 0.06, 0.22), (0.05, R + 1.60, z), m["trim"], (0, 0, -20), bevel=0, keep=1)


def _wheel(k: Kit, part: str, style: str) -> None:
    k.part(part)
    _wheel_into(k, _look(style))


def _wheel_into(k: Kit, m: dict) -> None:
    ruin, bucket = m["ruin"], m["bucket"]
    lost = (2, 3, 7, 12) if ruin else ()
    for s in (-1, 1):
        _ring(k, R - 0.52, R + 0.06, 0.30, s * 1.30, m["body"])
        _ring(k, R - 0.62, R - 0.50, 0.62, s * 1.30, m["trim"])
        _ring(k, 5.0, 5.35, 0.24, s * 1.12, m["trim"], 40)
        _ring(k, 1.9, 2.5, 0.30, s * 1.10, m["frame"], 28)
        for i in range(8):
            a = 360.0 * i / 8
            k.push((0, 0, 0), (0, 0, a))
            # a box spoke that narrows outwards, leaning out to its ring, with an edge flange
            k.prism([(1.7, -0.42), (R - 0.5, -0.22), (R - 0.5, 0.22), (1.7, 0.42)], 0.20, (0, 0, s * 1.18), m["body"], keep=True, fit=True)
            for e in (-1, 1):
                ln = R - 2.2
                k.box((ln, 0.07, 0.34), ((1.7 + R - 0.5) / 2, e * 0.33, s * 1.18), m["trim"], (0, 0, -e * math.degrees(math.atan2(0.20, ln))), bevel=0, keep=1)
            k.prism([(R - 1.5, 0.0), (R - 0.55, -0.95), (R - 0.55, 0.95)], 0.10, (0, 0, s * 1.18), m["trim"], keep=1)
            if k.near:
                for x in (R - 0.85, 2.1, 2.35):
                    for y in (-0.13, 0.13):
                        k.bolt((x, y, s * 1.295), (0, 0, s), r=0.06, mat=m["bright"])
            k.pop()
    for i in range(16):  # the chute plates between the rims, one behind each bucket
        k.push(rot=(0, 0, 360.0 * i / 16 - 90.0))
        k.box((0.12, 1.15, 2.5), (0.7, R - 0.72, 0), m["cast"], (0, 0, 34), bevel=0, keep=True)
        k.box((0.26, 0.26, 2.9), (-0.9, R - 0.28, 0), m["frame"], bevel=0.02, keep=1)
        if i not in lost:
            if ruin and i == 9:  # one hangs by its last bolts
                k.push((0.3, 0.2, 0.0), (0, 0, -9))
                _bucket(k, m, bucket)
                k.pop()
            else:
                _bucket(k, m, bucket)
        elif not k.far:
            for s in (-1, 1):
                k.box((0.9, 0.5, 0.12), (0.2, R + 0.15, s * 1.3), m["cast"], (0, 0, 12), bevel=0.01, keep=1)
        k.pop()
    # The hub: a stepped drum with bolted flanges each side.
    k.cyl(1.55, 3.0, (0, 0, 0), m["cast"], (90, 0, 0), bevel=0.05, seg=30, keep=True)
    for s in (-1, 1):
        k.push((0, 0, s * 1.5), (90 * s, 0, 0))
        k.lathe([(1.95, -0.2), (1.95, 0.05), (1.25, 0.14), (1.15, 0.30), (0.62, 0.34), (0.55, 0.52), (0.0, 0.56)], mat=m["trim"], seg=30, keep=True)
        if not k.far:
            for i in range(16):
                a = math.tau * i / 16
                k.cyl(0.085, 0.12, (math.cos(a) * 1.65, 0.12, math.sin(a) * 1.65), m["bright"], bevel=0, seg=6, keep=1)
        k.pop()


def build(k: Kit) -> None:
    for tail, style in (("", "clean"), ("Future", "future"), ("Ruin", "ruin")):
        _body(k, "Body" + tail, style)
        _wheel(k, "Wheel" + tail, style)
