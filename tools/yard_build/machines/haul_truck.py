"""Ochre's haul truck (planet/planets/ochre/sites.gd, OchreSites.truck): a rigid mine dump truck.

Its frame: the length along X with the cab at +X, wheels on the ground, the middle of the chassis at
the origin. What the game relies on and this keeps: wheels of 1.55 m at x -3.4 and 3.6; the dump
bed's own frame at (-1.2, 3.0, 0), tilted -6 degrees (-16 in ruins), with its side plates inside
z +-2.74 (Truck Stop OH-7 bolts its number plates there); nothing under the front bumper.

Parts: `Truck` (cleaned, rig yellow), `TruckFuture` (cleaned, cream enamel), `TruckRuin` (rusted, a
front wheel and the canopy gone, the glass broken) and `Crib`, the timbers that hold the ruin's
bare hub up while it stands on its wheels.
"""
import math

from kit import *  # noqa: F401,F403

NAME = "haul_truck"
YELLOW = "dcaf22"
YELLOW_D = "c08f1b"
TYRE = "191a1c"
WHEEL_R = 1.55
DECK = 3.30
BED = (-1.2, 3.0, 0.0)


def _hollow(k: Kit) -> None:
    """The last piece is a ring or a shell: its bounding box must not shade what stands inside it."""
    k._part.chunks[-1].obb = None


def _look(style: str) -> dict:
    if style == "ruin":
        y = "rusty:" + mix(YELLOW, "c9a56a", 0.35)
        return {"body": y, "trim": "rusty:" + mix(YELLOW_D, "a98a5c", 0.3), "frame": "rust:" + mix(RUST, GRAPHITE, 0.35), "rim": "rusty:" + mix(YELLOW_D, "a98a5c", 0.4),
            "cast": "rust:" + mix(RUST, GRAPHITE, 0.55), "deck": "rust:" + mix(RUST, STEEL_M, 0.35), "bed": "rust:" + mix(RUST, "b07a4a", 0.45), "bright": "rust:" + mix(RUST, STEEL_M, 0.5), "rail": "rusty:" + mix(YELLOW_D, "a98a5c", 0.4), "slat": "rust:" + mix(RUST, STEEL_M, 0.6), "ruin": True}
    if style == "future":
        return {"body": "paint:e4dccb", "trim": "paint:" + TEAL, "frame": "paint:" + STEEL_D, "rim": "paint:e4dccb",
            "cast": "steel:" + STEEL_D, "deck": "tread:" + STEEL, "bed": "worn:" + STEEL, "bright": "steel:" + STEEL, "rail": "paint:" + TEAL, "slat": "steel:" + STEEL, "ruin": False}
    return {"body": "worn:" + YELLOW, "trim": "worn:" + YELLOW_D, "frame": "worn:" + GRAPHITE, "rim": "worn:" + YELLOW,
        "cast": "worn:" + STEEL_D, "deck": "tread:" + STEEL_M, "bed": "worn:" + STEEL_M, "bright": "steel:" + STEEL, "rail": "paint:" + YELLOW_D, "slat": "worn:" + shade(STEEL, 0.8), "ruin": False}


# --- Wheels ----------------------------------------------------------------------------------------

def _tyre(k: Kit, w: float) -> None:
    """A tyre round local +Y, its middle at the origin: shoulders, bead, and lugs in two rows."""
    r, h = WHEEL_R, w / 2
    k.lathe([(0.84, -h * 0.72), (0.90, -h * 0.86), (1.12, -h), (1.30, -h * 0.98), (1.44, -h * 0.86), (r - 0.07, -h * 0.66),
        (r - 0.07, h * 0.66), (1.44, h * 0.86), (1.30, h * 0.98), (1.12, h), (0.90, h * 0.86), (0.84, h * 0.72)],
        mat="rubber:" + TYRE, seg=54 if k.far else 36, keep=True, caps=False, crease=48.0)
    _hollow(k)
    if k.far:
        return
    n = 22 if k.near else 14
    for i in range(n):
        for s in (-1, 1):
            k.push(rot=(0, -360.0 * (i + (0.5 if s > 0 else 0.0)) / n, 0))
            k.box((0.16, h * 0.98, 0.21), (r - 0.08, s * h * 0.49, 0), "rubber:" + shade(TYRE, 1.25), (s * 24, 0, 0), bevel=0.018, keep=True)
            _hollow(k)
            if k.near:  # the lug's shoulder, down the side
                k.box((0.26, 0.05, 0.17), (r - 0.24, s * h * 0.93, 0.0), "rubber:" + shade(TYRE, 1.15), (0, 0, s * 20), bevel=0, keep=True)
                _hollow(k)
            k.pop()


def _rim(k: Kit, m: dict, w: float, dish: float, drum: bool) -> None:
    """The rim and hub, seen from +Y (outside): the face lies `dish` inside the tyre's side."""
    h = w / 2
    face = h - dish
    k.lathe([(0.84, h * 0.66), (0.91, h * 0.84), (0.885, h * 0.91), (0.80, h * 0.82), (0.76, face + 0.03), (0.60, face - 0.02)],
        mat=m["rim"], seg=30, keep=True, caps=False, crease=30.0)
    _hollow(k)
    k.cyl(0.66, 0.06, (0, face - 0.02, 0), m["rim"], bevel=0.012, seg=28, keep=True)
    if not k.far:
        for i in range(14):
            a = math.tau * i / 14
            k.cyl(0.032, 0.07, (math.cos(a) * 0.56, face + 0.03, math.sin(a) * 0.56), m["bright"], bevel=0.006, seg=6, keep=False)
        for i in range(5):  # hand holes
            a = math.tau * (i + 0.5) / 5
            k.cyl(0.075, 0.012, (math.cos(a) * 0.71, face + 0.014, math.sin(a) * 0.71), "rubber:" + shade(TYRE, 0.7), bevel=0, seg=10, keep=False)
    if drum:  # the rear hub's final drive stands proud
        k.lathe([(0.46, face), (0.46, face + 0.16), (0.40, face + 0.22), (0.20, face + 0.25), (0.0, face + 0.25)], mat=m["cast"], seg=22, keep=True)
    else:
        k.lathe([(0.36, face), (0.34, face + 0.07), (0.22, face + 0.10), (0.18, face + 0.17), (0.0, face + 0.18)], mat=m["cast"], seg=20, keep=True)
    if k.near:
        for i in range(10):
            a = math.tau * i / 10
            r, y = (0.33, face + 0.235) if drum else (0.28, face + 0.09)
            k.cyl(0.022, 0.03, (math.cos(a) * r, y, math.sin(a) * r), m["bright"], bevel=0, seg=6, keep=True)


def _wheels(k: Kit, m: dict) -> None:
    for s in (-1, 1):
        turn = (90 * s, 0, 0)  # local +Y points out of the truck
        for z, dish, face in ((1.70, 0.1, False), (2.52, 0.30, True)):  # twin tyres at the back
            k.push((-3.4, WHEEL_R, s * z), turn)
            _tyre(k, 0.74)
            if face:
                _rim(k, m, 0.74, dish, True)
            k.pop()
        k.push((3.6, WHEEL_R, s * 2.38), turn)
        if m["ruin"] and s > 0:  # the lost wheel: a brake disc, the bare hub and its studs
            k.cyl(0.52, 0.07, (0, -0.28, 0), m["cast"], seg=24, keep=True)
            k.cyl(0.36, 0.26, (0, -0.14, 0), m["frame"], seg=18, keep=True)
            k.lathe([(0.20, 0.0), (0.18, 0.10), (0.0, 0.12)], mat=m["cast"], seg=14, keep=True)
            for i in range(10):
                a = math.tau * i / 10
                k.cyl(0.022, 0.12, (math.cos(a) * 0.29, 0.04, math.sin(a) * 0.29), m["bright"], bevel=0, seg=6, keep=False)
        else:
            _tyre(k, 1.02)
            _rim(k, m, 1.02, 0.20, False)
        k.pop()


# --- Chassis ----------------------------------------------------------------------------------------

def _chassis(k: Kit, m: dict) -> None:
    fr, cast = m["frame"], m["cast"]
    for s in (-1, 1):
        for i, x in enumerate((-4.2, -1.6, 1.0, 3.6)):  # box rails, a splice plate on each joint
            k.box((2.6, 0.62, 0.36), (x, 1.95, s * 0.95), fr, bevel=0.03, keep=True)
            if i and not k.far:
                k.box((0.36, 0.50, 0.03), (x - 1.3, 1.95, s * 1.14), cast, bevel=0.008, keep=1)
                if k.near:
                    k.bolts((x - 1.3, 1.95, s * 1.155), (0.12, 0, 0), (0, 0.17, 0), (0, 0, s), r=0.024, mat=m["bright"])
    for x in (-5.0, -1.9, 0.6, 2.4):
        k.box((0.36, 0.42, 1.6), (x, 1.92, 0), fr, bevel=0.02, keep=1)
    # Rear axle: the banjo, its tubes, the A-frame and two struts. Front axle: beams, struts, steering.
    k.lathe([(0.0, -0.62), (0.34, -0.55), (0.62, -0.22), (0.62, 0.22), (0.34, 0.55), (0.0, 0.62)], (-3.4, WHEEL_R, 0), cast, (90, 0, 0), seg=18, keep=True)
    k.cyl(0.36, 2.9, (-3.4, WHEEL_R, 0), cast, (90, 0, 0), bevel=0.02, seg=14, keep=True)
    k.cyl(0.24, 1.9, (-2.3, 1.55, 0), cast, (0, 0, 90), bevel=0.02, seg=12, keep=1)
    for s in (-1, 1):
        k.cyl(0.13, 0.85, (-4.25, 2.05, s * 0.55), m["bright"], (0, 0, 14), seg=12, keep=1)
        k.cyl(0.18, 0.45, (-4.19, 2.30, s * 0.55), m["trim"], (0, 0, 14), seg=12, keep=1)
        k.cyl(0.24, 0.95, (3.6, 2.25, s * 1.42), m["trim"], (s * -5, 0, 0), bevel=0.02, seg=14, keep=True)
        k.cyl(0.16, 0.75, (3.6, 1.60, s * 1.49), m["bright"], (s * -5, 0, 0), seg=12, keep=1)
        k.box((0.40, 0.40, 0.62), (3.6, WHEEL_R, s * 1.62), cast, bevel=0.05, keep=1)
        k.cyl(0.05, 1.45, (3.05, 1.42, s * 0.85), m["bright"], (90, 0, 0), bevel=0.006, seg=8, keep=1)
    # The engine and gearbox under the deck, the drive shaft behind them.
    k.box((2.3, 0.95, 1.15), (4.0, 1.98, 0), cast, bevel=0.06, keep=1)
    k.box((1.3, 0.75, 0.95), (1.7, 1.80, 0), "worn:" + GREEN if not m["ruin"] else cast, bevel=0.08, keep=1)
    k.cyl(0.10, 2.6, (-0.4, 1.70, 0), m["bright"], (0, 0, 90), seg=10, keep=1)
    # Between the axles: the fuel tank (+Z), the hydraulic tank and the air bottles (-Z).
    k.cyl(0.54, 1.75, (0.15, 1.72, 1.92), m["body"], (0, 0, 90), bevel=0.05, seg=26, keep=True)
    for x in (-0.38, 0.68):
        k.cyl(0.565, 0.10, (x, 1.72, 1.92), fr, (0, 0, 90), bevel=0.01, seg=26, keep=1)
        k.box((0.12, 0.5, 0.5), (x, 1.85, 1.35), fr, bevel=0.01, keep=1)
    k.cyl(0.09, 0.08, (0.15, 2.28, 1.92), m["bright"], seg=12, keep=False)
    k.box((1.25, 0.95, 0.72), (0.45, 1.78, -1.75), m["body"], bevel=0.09, keep=True)
    k.box((0.80, 0.55, 0.03), (0.45, 1.78, -2.12), "panel:" + (m["trim"].split(":")[1]), bevel=0.006, fit=True, keep=1)
    for z in (-1.50, -1.98):
        k.cyl(0.17, 0.85, (-0.95, 1.62, z), m["cast"], (0, 0, 90), bevel=0.05, seg=14, keep=1)
    if not k.far:
        k.tube([(0.1, 1.35, -1.9), (0.1, 1.2, -1.6), (-1.6, 1.25, -1.2), (-3.0, 1.75, -1.05)], 0.035, keep=1, bend=0.15)
        k.tube([(0.9, 1.35, 1.6), (1.3, 1.3, 1.2), (2.6, 1.5, 0.8)], 0.035, keep=1, bend=0.15)


def _nose(k: Kit, m: dict) -> None:
    body, trim, fr = m["body"], m["trim"], m["frame"]
    # The radiator: a deep surround, a recessed core, thick slats.
    k.box((0.16, 1.72, 2.36), (5.36, 2.40, 0), "rubber:0e0f10", bevel=0, keep=True)
    for s in (-1, 1):
        k.box((0.50, 1.86, 0.20), (5.42, 2.38, s * 1.22), body, bevel=0.04, keep=True, fit=True)
    k.box((0.50, 0.22, 2.64), (5.42, 3.20, 0), body, bevel=0.04, keep=True)
    k.box((0.34, 0.12, 2.24), (5.46, 2.44, 0), trim, bevel=0.02, keep=True)
    n = 13 if k.near else (7 if k.low else 5)
    for i in range(n):
        y = 1.62 + 1.42 * (i + 0.5) / n
        if abs(y - 2.44) < 0.07:
            continue
        if m["ruin"] and i in (3, 8):  # two slats hang by one end
            k.box((0.05, 0.035, 2.1), (5.53, y - 0.10, 0.02), m["cast"], (0, 0, 0) if k.far else (5 if i == 3 else -6, 0, 30), bevel=0, keep=1)
            continue
        k.box((0.10, 0.05 if k.near else 0.07, 2.22), (5.52, y, 0), m["slat"], (0, 0, 30), bevel=0, keep=True)
    # The bumper: a deep beam with tow eyes, lamps let into its ends. Its underside is at 1.42.
    k.box((0.34, 0.42, 1.76), (5.56, 1.64, 0), trim, bevel=0.05, keep=True)
    for s in (-1, 1):
        k.box((0.34, 0.42, 1.72), (5.54, 1.64, s * 1.74), trim, (0, s * -4, 0), bevel=0.05, keep=True)
        k.box((0.10, 0.20, 0.09), (5.76, 1.62, s * 0.62), fr, bevel=0.02, keep=1)
        k.cyl(0.05, 0.16, (5.80, 1.62, s * 0.62), m["bright"], (90, 0, 0), bevel=0, seg=8, keep=False)
        k.hazard((0.95, 0.26), (5.725, 1.65, s * 1.95), (0, 90, 0), keep=True) if not m["ruin"] else None
        # headlamps, two a side, in a steel bezel over the bumper
        k.box((0.20, 0.44, 0.92), (5.44, 2.12, s * 1.88), body, bevel=0.03, keep=True)
        for z in (1.68, 2.08):
            k.cyl(0.165, 0.09, (5.56, 2.12, s * z), m["cast"], (0, 0, -90), bevel=0.01, seg=18, keep=1)
            if m["ruin"] and s > 0 and z > 2:
                k.cyl(0.13, 0.03, (5.60, 2.12, s * z), "rubber:0b0b0c", (0, 0, -90), bevel=0, seg=14, keep=1)
                continue
            k.lathe([(0.135, 0.0), (0.12, 0.03), (0.0, 0.05)], (5.60, 2.12, s * z), "lamp:" + LAMP, (0, 0, -90), seg=16, keep=True)
    # Ladders at both front corners, from knee height to the deck.
    for s in (-1, 1):
        if m["ruin"] and s > 0:
            continue
        for dz in (-0.26, 0.26):
            k.tube([(5.84, 0.55, s * 2.42 + dz), (5.84, 2.9, s * 2.42 + dz), (5.62, 3.35, s * 2.42 + dz), (5.62, 4.2, s * 2.42 + dz)], 0.026, m["rail"], seg=7, bend=0.12, keep=1)
        for i in range(7):
            k.box((0.09, 0.03, 0.52), (5.84, 0.68 + i * 0.37, s * 2.42), m["bright"], bevel=0, keep=1)


def _deck(k: Kit, m: dict) -> None:
    body, rail = m["body"], m["rail"]
    for i, z in enumerate((-2.02, -0.68, 0.68, 2.02)):
        for x in (3.62, 4.94):
            k.box((1.30, 0.09, 1.33), (x, DECK, z), m["deck"], bevel=0.012, keep=True)
    k.box((0.08, 0.26, 5.44), (5.62, DECK - 0.04, 0), body, bevel=0.02, keep=True)
    # Wings over the front wheels: a skirt that follows the tyre.
    arch = [(2.92, 3.24), (2.92, 2.95), (3.25, 3.13), (3.6, 3.19), (3.95, 3.13), (4.55, 2.78), (4.9, 2.42), (5.55, 2.36), (5.55, 3.24)]
    for s in (-1, 1):
        k.prism(arch, 0.08, (0, 0, s * 2.68), body, keep=True, fit=True)
        for x in (3.62, 4.94):
            k.box((0.10, 0.10, 1.1), (x, DECK - 0.09, s * 1.9), m["frame"], bevel=0, keep=1)
    # Handrails: round the front and both sides, a gap at each ladder.
    y0, y1 = DECK + 0.05, DECK + 0.98
    runs = [[(5.55, -2.05), (5.55, 0.36)], [(5.05, -2.66), (2.98, -2.66)]] if m["ruin"] else [[(5.55, -2.05), (5.55, 2.05)], [(5.05, -2.66), (2.98, -2.66)], [(5.05, 2.66), (2.98, 2.66)]]
    for a, b in runs:
        ln = math.dist(a, b)
        n = max(2, round(ln / 0.8))
        for y in (y1, y0 + 0.48):
            k.tube([(a[0], y, a[1]), (b[0], y, b[1])], 0.026, rail, seg=7, keep=True if y == y1 else 1)
        for i in range(n + 1):
            t = i / n
            k.tube([(a[0] + (b[0] - a[0]) * t, y0 - 0.02, a[1] + (b[1] - a[1]) * t), (a[0] + (b[0] - a[0]) * t, y1, a[1] + (b[1] - a[1]) * t)], 0.024, rail, seg=7, keep=1)
    # On the deck beside the cab: the hood over the engine, two air cleaners, the battery box.
    k.box((1.75, 0.34, 1.5), (4.50, DECK + 0.21, -0.55), body, bevel=0.06, keep=True, fit=True)
    k.vent(0.95, 0.20, (4.50, DECK + 0.21, -1.31), m["trim"], (0, 180, 0), slats=4, depth=0.04)
    for x in (3.35, 3.90):
        k.lathe([(0.21, 0.0), (0.235, 0.03), (0.235, 0.62), (0.26, 0.65), (0.26, 0.74), (0.10, 0.82), (0.0, 0.83)], (x, DECK + 0.05, -1.78), m["cast"], seg=20, keep=True)
        k.cyl(0.242, 0.05, (x, DECK + 0.33, -1.78), m["bright"], bevel=0.006, seg=20, keep=1)
    k.box((0.85, 0.52, 0.55), (4.75, DECK + 0.31, -2.02), body, bevel=0.03, keep=True, fit=True)
    k.quad((0.26, 0.26), (4.75, DECK + 0.33, -2.297), body + "@tools", (0, 180, 0), keep=False)
    # Two exhaust stacks behind the hood, their heat shields and rain caps.
    for i, z in enumerate((-0.95, -0.35)):
        k.cyl(0.105, 1.75, (3.18, DECK + 0.90, z), "rust:" + mix(RUST, GRAPHITE, 0.6), bevel=0.01, seg=14, keep=True)
        k.cyl(0.155, 0.95, (3.18, DECK + 0.72, z), m["cast"], bevel=0.012, seg=16, keep=1)
        k.cyl(0.125, 0.015, (3.14, DECK + 1.83, z), m["cast"], (0, 0, 32 if i else 58), bevel=0, seg=14, keep=1)


def _cab(k: Kit, m: dict) -> None:
    """The cab over the left front wheel: x 3.50 to 5.20, z 0.55 to 2.40, to 5.05 at the roof."""
    body, ruin = m["body"], m["ruin"]
    x0, x1, z0, z1, y0 = 3.50, 5.18, 0.55, 2.40, DECK + 0.05
    sill, head, top = y0 + 0.72, y0 + 1.52, y0 + 1.60
    cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    k.box((w, 0.72, d), (cx, y0 + 0.36, cz), body, bevel=0.05, keep=True, fit=True)
    k.box((w - 0.12, head - sill + 0.02, d - 0.12), (cx, (sill + head) / 2, cz), "rubber:0a0c0e", bevel=0, keep=True)  # the dark inside
    _hollow(k)
    slant = 0.10  # the windscreen leans out at the top
    for x, lean in ((x0 + 0.06, 0), (x1 - 0.04, slant)):
        for z in (z0 + 0.06, z1 - 0.06):
            k.box((0.11, head - sill + 0.06, 0.11), (x + lean / 2, (sill + head) / 2, z), body, (0, 0, -math.degrees(math.atan2(lean, head - sill))), bevel=0.02, keep=True)
    k.box((0.09, head - sill, 0.09), (cx - 0.12, (sill + head) / 2, z1 - 0.05), body, bevel=0.015, keep=1)
    k.box((w + 0.42, 0.11, d + 0.20), (cx + 0.14, top, cz), body, bevel=0.04, keep=True)
    k.box((w - 0.3, 0.12, d - 0.4), (cx, top + 0.10, cz), m["trim"], bevel=0.04, keep=1)
    glass = "steel:26343c" if not ruin else "steel:20262a"
    gh = head - sill
    if ruin:  # shards left along the sill and one corner
        for z, hh, t in ((z0 + 0.35, 0.24, 9), (z0 + 0.85, 0.15, -12), (z1 - 0.35, 0.40, 16)):
            k.prism([(-0.26, 0), (0.26, 0), (0.05, hh), (-0.12, hh * 0.6)], 0.015, (x1 + 0.01, sill, z), glass, (0, 90, 0), keep=1)
    else:
        k.box((0.02, gh * 1.0, d - 0.26), (x1 - 0.03 + slant / 2 + 0.03, (sill + head) / 2, cz), glass, (0, 0, -math.degrees(math.atan2(slant, gh))), bevel=0, keep=True)
        k.box((0.62, gh - 0.06, 0.02), (x1 - 0.42, (sill + head) / 2, z1 - 0.045), glass, bevel=0, keep=True)
        for zz in (cz - 0.30, cz + 0.42):  # wipers
            k.box((0.02, 0.50, 0.025), (x1 + 0.045, sill + 0.26, zz), "rubber:" + RUBBER, (28, 0, -7), bevel=0, keep=False)
    k.box((0.55, gh - 0.06, 0.02), (x0 + 0.42, (sill + head) / 2, z1 - 0.045), glass, bevel=0, keep=True)
    k.box((w - 0.4, gh - 0.1, 0.02), (cx, (sill + head) / 2, z0 + 0.045), glass, bevel=0, keep=1)
    # The door's seams, handle and grab rail; an air conditioner behind; horns and a beacon on the roof.
    if not k.far:
        k.box((0.86, 0.66, 0.02), (cx - 0.18, y0 + 0.38, z1 + 0.004), "panel:" + m["trim"].split(":")[1] if not ruin else m["trim"], bevel=0.006, fit=True, keep=1)
        k.handle(0.22, (cx + 0.14, y0 + 0.55, z1 + 0.014), m["bright"], (0, 0, 90))
        k.tube([(x1 - 0.30, y0 + 0.1, z1 + 0.01), (x1 - 0.30, y0 + 0.1, z1 + 0.09), (x1 - 0.30, y0 + 1.1, z1 + 0.09), (x1 - 0.30, y0 + 1.1, z1 - 0.02)], 0.018, m["rail"], seg=6, bend=0.05, keep=False)
        k.vent(0.7, 0.35, (x0 - 0.005, y0 + 0.42, cz), m["trim"], (0, -90, 0), slats=6)
        for z in (cz - 0.18, cz + 0.02):
            k.lathe([(0.02, 0.0), (0.03, 0.22), (0.075, 0.34)], (cx + 0.1, top + 0.22, z), m["bright"], (0, 0, -90), seg=12, keep=False, caps=False)
    if not ruin:
        k.cyl(0.085, 0.05, (x0 + 0.25, top + 0.18, z1 - 0.3), m["cast"], seg=14, keep=1)
        k.cyl(0.07, 0.14, (x0 + 0.25, top + 0.27, z1 - 0.3), "pilot:" + AMBER, bevel=0.02, seg=14, keep=True)
        for i in range(3):  # work lamps under the visor
            k.box((0.07, 0.10, 0.20), (x1 + 0.30, top - 0.08, z0 + 0.35 + i * 0.57), m["cast"], bevel=0.01, keep=1)
            k.lamp((0.012, 0.07, 0.165), (x1 + 0.34, top - 0.08, z0 + 0.35 + i * 0.57))
    # Mirrors on their arms.
    for z, s in ((z1, 1), (-2.62, -1)):
        if ruin and s > 0:
            continue
        x, y = 5.42, DECK + 1.20
        k.tube([(5.50, DECK + 0.7, z), (5.60, y - 0.3, z + s * 0.12), (5.60, y + 0.3, z + s * 0.12)], 0.02, m["rail"], seg=6, bend=0.05, keep=1)
        k.box((0.07, 0.52, 0.30), (5.60, y + 0.05, z + s * 0.18), m["cast"], (0, s * 8, 0), bevel=0.02, keep=1)
        k.box((0.01, 0.46, 0.25), (5.562, y + 0.05, z + s * 0.18), "steel:cfd8dd", (0, s * 8, 0), bevel=0, keep=False)


# --- The dump bed --------------------------------------------------------------------------------------

def _bed(k: Kit, m: dict) -> None:
    ruin = m["ruin"]
    body, inside, rib = m["body"], m["bed"], m["trim"]
    k.push(BED, (0, 0, -16.0 if ruin else -6.0))
    xs = [-4.0, -2.75, -1.45, -0.15, 1.15, 2.40, 3.30]

    def rim(x):  # the top edge falls towards the open tail
        return 1.55 + 1.10 * (x + 4.0) / 7.3
    for i in range(len(xs) - 1):
        a, b = xs[i], xs[i + 1]
        w = b - a
        for z in (-1.28, 1.28):  # floor plates
            k.box((w - 0.008, 0.16, 2.54), ((a + b) / 2, 0.0, z), inside, bevel=0.01, keep=True)
        for s in (-1, 1):
            z = s * 2.52
            low = 0.42 if i == 0 else 0.0  # the tail end is cut back
            nose = 0.59 if i == len(xs) - 2 else 0.0  # the last plate meets the leaning headboard
            poly = [(a + low, -0.06), (b, -0.06), (b + nose, rim(b + nose)), (a, rim(a))]
            k.prism(poly, 0.10, (0, 0, z), body, keep=True, fit=True)
            k.prism([(x, y) for x, y in poly], 0.02, (0, 0, z - s * 0.062), inside, keep=1, fit=True)
            # the top rail, following the edge
            e = b + nose
            sl = math.degrees(math.atan2(rim(e) - rim(a), e - a))
            k.box(((e - a) / math.cos(math.radians(sl)) + 0.02, 0.17, 0.20), ((a + e) / 2, (rim(a) + rim(e)) / 2, z), rib, (0, 0, sl), bevel=0.03, keep=True)
            if i:  # upright ribs, wider at the foot
                h = rim(a)
                k.prism([(-0.10, 0), (0.10, 0), (0.075, h - 0.04), (-0.075, h - 0.04)], 0.14, (a, -0.04, z + s * 0.09), rib, keep=True)
                k.box((0.30, 0.12, 0.05), (a, 0.04, z + s * 0.17), m["cast"], bevel=0.01, keep=False)
            if k.near:
                for y in (0.14, rim((a + b) / 2) - 0.2):
                    for t in (0.2, 0.8):
                        k.bolt((a + w * t, y, z + s * 0.052), (0, 0, s), r=0.022, mat=m["bright"])
    # Floor beams and the two long bearers underneath; hinge lugs at the tail.
    for i, x in enumerate((-3.4, -2.1, -0.8, 0.5, 1.8, 2.9)):
        k.box((0.20, 0.24, 4.9), (x, -0.18, 0), rib, bevel=0.02, keep=1)
    for s in (-1, 1):
        k.box((6.6, 0.26, 0.26), (-0.2, -0.36, s * 0.95), m["frame"], bevel=0.02, keep=True)
        k.box((0.34, 0.46, 0.16), (-3.3, -0.62, s * 0.95), m["cast"], bevel=0.03, keep=1)
        k.cyl(0.10, 0.34, (-3.3, -0.74, s * 0.95), m["bright"], (90, 0, 0), seg=12, keep=False)
    # The tail plate, turned up and stiffened.
    k.box((0.62, 0.12, 4.9), (-4.22, 0.09, 0), inside, (0, 0, -18), bevel=0.02, keep=True)
    k.box((0.14, 0.20, 5.0), (-4.50, 0.14, 0), rib, (0, 0, -18), bevel=0.03, keep=True)
    # The headboard leans forward; on it the canopy that shields the cab, on gussets.
    lean = -math.degrees(math.atan2(0.6, 2.75))
    hb = 2.82
    for z in (-1.70, 0.0, 1.70):
        k.box((0.12, hb, 1.69), (3.60, 1.33, z), body, (0, 0, lean), bevel=0.012, keep=True, fit=True)
        k.box((0.02, hb - 0.1, 1.6), (3.53, 1.33, z), inside, (0, 0, lean), bevel=0, keep=1)
    for z in (-2.45, -0.85, 0.85, 2.45):
        k.box((0.16, hb, 0.17), (3.73, 1.31, z), rib, (0, 0, lean), bevel=0.02, keep=True)
    for y, x in ((0.55, 3.55), (1.45, 3.75)):
        k.box((0.13, 0.17, 4.9), (x, y, 0), rib, (0, 0, lean), bevel=0.02, keep=1)
    if ruin:  # the canopy broke off: a torn edge and one bent stub
        for z, ln, t in ((-1.9, 0.9, -28), (-0.9, 0.45, 12), (0.3, 0.3, -6), (1.5, 0.55, 20)):
            k.prism([(0, -0.5), (ln, -0.42), (ln * 0.7, 0.05), (ln * 0.95, 0.4), (0, 0.5)], 0.06, (3.92, 2.68, z), body, (-90 + t * 0.4, 0, t), keep=True)
    else:
        k.push((3.90, 2.70, 0), (0, 0, 7.0))
        for z in (-1.76, 0.0, 1.76):
            k.box((2.62, 0.10, 1.75), (1.30, 0, z), body, bevel=0.014, keep=True, fit=True)
        for z in (-2.45, -0.85, 0.85, 2.45):
            k.prism([(0.0, -0.34), (0.12, -0.36), (2.55, -0.13), (2.55, -0.05), (0.0, -0.05)], 0.12, (0, 0, z), rib, keep=True)
        k.box((0.14, 0.24, 5.32), (2.62, -0.02, 0), rib, bevel=0.03, keep=True)
        for s in (-1, 1):
            k.box((2.6, 0.22, 0.10), (1.30, 0.06, s * 2.62), rib, bevel=0.02, keep=True)
            k.lamp((0.012, 0.09, 0.26), (2.70, -0.02, s * 1.9), "pilot:" + AMBER)
        k.pop()
    k.pop()
    # The rams that lift it, from the frame to the bed's bearers.
    for s in (-1, 1):
        foot, top = np.array([0.35, 1.55, s * 0.62]), np.array([1.05, 2.45, s * 0.62]) if not ruin else np.array([1.0, 2.05, s * 0.62])
        mid = foot + (top - foot) * 0.6
        k.tube([foot, mid], 0.14, m["trim"], seg=12, keep=1, close_ends=True)
        k.tube([mid, top], 0.085, m["bright"], seg=10, keep=1)
    # Mud flaps and tail lamps.
    for s in (-1, 1):
        if not (ruin and s > 0):
            k.box((0.03, 0.95, 1.35), (-5.28, 1.62, s * 2.1), "rubber:" + RUBBER, (0, 0, -5), bevel=0, keep=1)
        k.box((0.26, 0.10, 1.5), (-5.2, 2.10, s * 1.7), m["frame"], bevel=0.02, keep=1)
        k.box((0.08, 0.16, 0.36), (-5.52, 1.98, s * 0.72), m["cast"], bevel=0.012, keep=1)
        k.box((0.012, 0.11, 0.30), (-5.566, 1.98, s * 0.72), "paint:a8281c", bevel=0, keep=1)


def _truck(k: Kit, part: str, style: str) -> None:
    m = _look(style)
    k.part(part)
    _chassis(k, m)
    _wheels(k, m)
    _nose(k, m)
    _deck(k, m)
    _cab(k, m)
    _bed(k, m)


def _crib(k: Kit) -> None:
    k.part("Crib")
    for layer in range(4):
        for i in (-1, 1):
            along = layer % 2 == 0
            k.box((1.15, 0.28, 0.26) if along else (0.26, 0.28, 1.15), (3.6 + (0 if along else i * 0.36), 0.14 + layer * 0.28, 1.62 + (i * 0.36 if along else 0)),
                "wood:" + shade(WOODC, 0.75 + 0.06 * (layer + i)), (0, i * 2 + layer, 0), bevel=0.015, keep=True)
    k.box((0.55, 0.06, 0.55), (3.6, 1.15, 1.62), "rust:" + RUST, bevel=0.01, keep=True)


def build(k: Kit) -> None:
    _truck(k, "Truck", "clean")
    _truck(k, "TruckFuture", "future")
    _truck(k, "TruckRuin", "ruin")
    _crib(k)
