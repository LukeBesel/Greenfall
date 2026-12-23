"""The Air Scrubber (automation/hub.gd `_build_scrubber`, the "air_scrubber" build): a settlers' filter
tower on a skid. Up to six stand in a row, 1.6 m apart, each turned a little.

Front +Z, origin on the ground. What the game relies on and this keeps: the 1.45 m square skid, the
1.16 m square body up to about 1.65 m, the fan's pivot on top at (0, 1.95, 0) turning round the
upright axis, the build's dust puff at (0, 2.2, 0), the small light in front at (0, 1.4, 0.9) and a
back duct no further out than z -0.9.

Parts: `Scrubber` (everything that stands still) and `Fan` (the rotor round its own origin, its
shaft along +Y).
"""
import math

from kit import *  # noqa: F401,F403
from kit import _rot_to as kit_rot

NAME = "scrubber"

B = 0.58             # half the body
BASE = 0.15          # underside of the body (top of the skid's deck)
TOP = 1.62           # top of the body
FAN_Y = 1.95         # the fan's pivot (automation/hub.gd)
SHROUD = (0.50, 0.57, 2.02)  # inner radius, outer radius, top
STACK = (-0.26, -0.76)       # the clean-air stack's x, z
STACK_TOP = 2.42
CASSETTES = (0.82, 1.09, 1.36)


def _stud(k: Kit, pos, normal, r=0.013) -> None:
    if k.near:
        k.cyl(r, r * 0.9, pos, "steel:" + STEEL_M, kit_rot(normal), bevel=0, seg=6, keep=True)


def _ring(k: Kit, r: float, y: float, tube_r: float, mat: str, n: int = 24, keep=True) -> None:
    pts = [(r * math.cos(2 * math.pi * i / n), y, r * math.sin(2 * math.pi * i / n)) for i in range(n + 1)]
    k.tube(pts, tube_r, mat, seg=5, bend=0.0, keep=keep)


def _slats(k: Kit, w, h, pos, rot, n) -> None:
    """Low's stand-in for a vent's slats."""
    if not k.low:
        return
    k.push(pos, rot)
    for i in range(n):
        k.box((w * 0.94, h / n * 0.5, 0.008), (0, -h / 2 + h * (i + 0.5) / n, 0.006), "paint:" + shade(CREAM_D, 0.9), (-32, 0, 0), bevel=0, keep=True)
    k.pop()


def _skid(k: Kit) -> None:
    k.box((1.40, 0.035, 1.40), (0, BASE - 0.0175, 0), "tread:" + STEEL_M, bevel=0.008, keep=True)
    if k.far:
        k.box((1.45, 0.11, 1.45), (0, 0.055, 0), "worn:" + shade(GRAPHITE, 1.5), bevel=0, keep=True)
        return
    for sx in (-1, 1):
        k.box((0.14, 0.115, 1.45), (sx * 0.655, 0.0575, 0), "worn:" + shade(GRAPHITE, 1.5), bevel=0.02, keep=True)
        # fork pockets through the runners
        for z in (-0.36, 0.36):
            k.box((0.012, 0.055, 0.24), (sx * 0.722, 0.06, z), "steel:" + shade(IRON, 0.55), bevel=0, ao=0.6)
    for z in (-0.655, 0.0, 0.655):
        k.box((1.18, 0.09, 0.12), (0, 0.06, z), "worn:" + shade(GRAPHITE, 1.5), bevel=0, keep=1)
    for sx in (-1, 1):  # lifting eyes on the corners
        for sz in (-1, 1):
            k.box((0.04, 0.10, 0.10), (sx * 0.675, BASE + 0.045, sz * 0.655), "worn:" + STEEL_M, bevel=0, keep=False)
            k.cyl(0.026, 0.05, (sx * 0.675, BASE + 0.055, sz * 0.655), "steel:" + shade(IRON, 0.6), (0, 0, 90), bevel=0, seg=8)


def _body(k: Kit) -> None:
    shell = "worn:" + CREAM
    frame = "paint:" + TEAL
    h = TOP - BASE
    k.box((2 * B, h, 2 * B), (0, BASE + h / 2, 0), shell, bevel=0.03, keep=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((0.10, h + 0.05, 0.10), (sx * (B + 0.005), BASE + h / 2 + 0.025, sz * (B + 0.005)), frame, bevel=0.02, keep=True)
            k.box((0.125, 0.085, 0.125), (sx * (B + 0.005), TOP - 0.01, sz * (B + 0.005)), "paint:" + ORANGE, bevel=0.012, keep=True)
            k.box((0.13, 0.05, 0.13), (sx * (B + 0.005), BASE + 0.025, sz * (B + 0.005)), "steel:" + STEEL_D, bevel=0)
    # The top frame, the deck plate under the shroud, the kick rails and the rail over the plenum.
    k.box((1.14, 0.03, 1.14), (0, TOP + 0.012, 0), "plate:" + STEEL_M, bevel=0, keep=True)
    for yaw in (0, 90, 180, 270):
        k.push((0, 0, 0), (0, yaw, 0))
        k.box((1.07, 0.09, 0.08), (0, TOP + 0.035, B + 0.012), frame, bevel=0.02, keep=True)
        k.box((1.07, 0.085, 0.04), (0, BASE + 0.045, B + 0.006), "steel:" + STEEL_D, bevel=0, keep=1)
        k.box((1.07, 0.05, 0.035), (0, 0.635, B + 0.008), frame, bevel=0.01, keep=1)
        k.pop()
    if k.far:
        for yaw in (0, 90, 180, 270):
            k.push((0, 0, 0), (0, yaw, 0))
            k.box((0.80, 0.30, 0.01), (0, 0.40, B + 0.004), "steel:" + shade(IRON, 0.7), bevel=0, keep=True)
            k.pop()
        k.box((0.30, 0.44, 0.14), (0.335, 1.20, B + 0.07), "paint:" + mix(NAVY, CREAM_D, 0.35), bevel=0, keep=True)
        return
    # The plenum's louvres on all four sides (the back one is shorter: the duct leaves beside it).
    for yaw, w, x in ((0, 0.84, 0.0), (90, 0.84, 0.0), (-90, 0.84, 0.0), (180, 0.46, -0.25)):
        k.push((0, 0, 0), (0, yaw, 0))
        k.vent(w, 0.30, (x, 0.40, B + 0.008), "paint:" + CREAM_D, slats=6)
        _slats(k, w, 0.30, (x, 0.40, B + 0.008), (0, 0, 0), 4)
        k.pop()


def _cassettes(k: Kit) -> None:
    """Three filter cassettes a side: a drawer front with a perforated strip, two latches, a pull."""
    if k.far:
        for sx in (-1, 1):
            k.box((0.05, 0.80, 0.96), (sx * (B + 0.02), 1.09, 0), "paint:" + CREAM_D, bevel=0, keep=True)
        return
    for sx in (-1, 1):
        for i, y in enumerate(CASSETTES):
            x = sx * (B + 0.022)
            tone = ("paint:" + CREAM_D, "chipped:" + shade(CREAM_D, 0.94), "worn:" + CREAM_D)[(i + (sx > 0)) % 3]
            k.box((0.05, 0.235, 0.95), (x, y, 0), tone, bevel=0.012, keep=True)
            k.box((0.008, 0.12, 0.56), (x + sx * 0.026, y - 0.015, 0), "perf:" + STEEL_D, bevel=0, keep=1)
            if k.near:
                k.handle(0.24, (x + sx * 0.03, y - 0.015, 0), "steel:" + STEEL, (0, sx * 90, 90), stand=0.04, r=0.009)
            else:
                k.box((0.02, 0.022, 0.26), (x + sx * 0.045, y - 0.015, 0), "steel:" + STEEL, bevel=0, keep=True)
            k.box((0.006, 0.035, 0.11), (x + sx * 0.027, y + 0.082, -0.30 * sx), "steel:" + STEEL_D, bevel=0)  # tag holder
            k.quad((0.10, 0.026), (x + sx * 0.031, y + 0.082, -0.30 * sx), "paint:fff3d8@label", (0, sx * 90, 0))
            for sz in (-1, 1):  # over-centre latches onto the posts
                k.box((0.022, 0.085, 0.075), (x + sx * 0.03, y, sz * 0.455), "steel:" + STEEL_M, bevel=0.006, keep=False)
                k.box((0.03, 0.03, 0.04), (x + sx * 0.012, y, sz * 0.505), "steel:" + STEEL, bevel=0, keep=False)
        # the cassettes' guide rails between them
        for y in (0.955, 1.225):
            k.box((0.03, 0.022, 0.99), (sx * (B + 0.012), y, 0), "steel:" + STEEL_D, bevel=0, keep=False)


def _front(k: Kit) -> None:
    z = B
    # The service door: pressed panel, two hinges, a bar handle, its barcode label.
    k.box((0.56, 0.80, 0.02), (-0.19, 1.10, z + 0.008), "panel:" + CREAM, bevel=0.006, fit=True, keep=1)
    for su in (-1, 1):
        for sv in (-1, 1):
            _stud(k, (-0.19 + su * 0.245, 1.10 + sv * 0.365, z + 0.02), (0, 0, 1), r=0.011)
    for y in (0.86, 1.34):
        k.cyl(0.016, 0.10, (-0.485, y, z + 0.018), "steel:" + STEEL_M, seg=6, bevel=0, keep=False)
    k.handle(0.22, (0.045, 1.08, z + 0.018))
    k.box((0.18, 0.055, 0.008), (-0.24, 1.40, z + 0.02), "steel:" + STEEL_D, bevel=0)
    k.quad((0.16, 0.035), (-0.24, 1.40, z + 0.0245), "paint:fff3d8@label")
    k.quad((0.36, 0.05), (-0.19, 0.76, z + 0.0185), "paint:ffffff@marks")
    # Hazard ends on the top rail: the rotor turns just above.
    for sx in (-1, 1):
        k.hazard((0.20, 0.06), (sx * 0.40, TOP + 0.035, z + 0.0525))
    # The control box: navy face, the amber pilot lamp under a hood, two tell-tales, an isolator.
    cx, cy, cz = 0.335, 1.20, z + 0.07
    k.box((0.30, 0.44, 0.14), (cx, cy, cz), "worn:" + CREAM_D, bevel=0.025, keep=1)
    k.box((0.25, 0.38, 0.012), (cx, cy, cz + 0.071), "panel:" + NAVY, bevel=0, fit=True, keep=1)
    k.box((0.32, 0.02, 0.17), (cx, cy + 0.225, cz + 0.012), "steel:" + STEEL_D, bevel=0)  # drip hood
    k.cyl(0.043, 0.022, (cx, cy + 0.10, cz + 0.083), "steel:" + STEEL_D, (90, 0, 0), bevel=0.005, seg=12)
    k.cyl(0.031, 0.022, (cx, cy + 0.10, cz + 0.096), "pilot:" + AMBER, (90, 0, 0), bevel=0, seg=12, keep=1)
    for i, c in enumerate((WARM, "ffb060")):
        k.lamp((0.045, 0.03, 0.01), (cx - 0.045 + i * 0.09, cy + 0.005, cz + 0.08), "pilot:" + c)
    k.cyl(0.04, 0.028, (cx, cy - 0.10, cz + 0.088), "steel:" + STEEL_D, (90, 0, 0), bevel=0.004, seg=10)
    k.box((0.02, 0.075, 0.028), (cx, cy - 0.10, cz + 0.108), "rubber:" + IRON, (0, 0, 35), bevel=0)
    k.quad((0.045, 0.045), (cx + 0.08, cy - 0.15, cz + 0.079), "paint:ffffff@dot")
    # The filter gauge above the door with its two copper sense lines into the wall.
    gx, gy = 0.335, 1.52
    k.cyl(0.062, 0.035, (gx, gy, z + 0.02), "steel:" + STEEL_M, (90, 0, 0), bevel=0.006, seg=12, keep=False)
    k.cyl(0.05, 0.008, (gx, gy, z + 0.038), "paint:" + CREAM, (90, 0, 0), bevel=0, seg=12, keep=False)
    k.box((0.006, 0.042, 0.004), (gx + 0.01, gy + 0.008, z + 0.043), "paint:" + GRAPHITE, (0, 0, -40), bevel=0, keep=False)
    k.tube([(gx - 0.06, gy, z + 0.02), (gx - 0.14, gy, z + 0.02), (gx - 0.14, gy - 0.05, z + 0.02), (gx - 0.14, gy - 0.05, z)], 0.007, "steel:" + COPPER, seg=5, bend=0.015, keep=False)
    k.tube([(gx + 0.06, gy, z + 0.02), (gx + 0.12, gy, z + 0.02), (gx + 0.12, gy - 0.07, z + 0.02)], 0.007, "steel:" + COPPER, seg=5, bend=0.015, keep=False)
    # Power: conduit down from the box to a gland on the deck, the lead away over the skid's edge.
    k.tube([(cx + 0.08, cy - 0.22, cz), (cx + 0.08, 0.30, cz), (cx + 0.08, 0.24, cz - 0.04)], 0.018, "steel:" + STEEL_M, seg=6, bend=0.03, keep=False)
    k.box((0.09, 0.10, 0.07), (cx + 0.08, 0.215, z + 0.045), "steel:" + STEEL_D, bevel=0.012)
    k.tube([(cx + 0.125, 0.20, z + 0.045), (cx + 0.22, 0.17, z + 0.06), (cx + 0.30, 0.16, z + 0.10), (0.62, 0.155, 0.71), (0.66, 0.03, 0.79), (0.50, 0.02, 0.83), (0.30, 0.02, 0.74)], 0.014, "rubber:" + RUBBER, seg=6, bend=0.07, keep=False)


def _back(k: Kit) -> None:
    z = -B
    sx_, sz_ = STACK
    pipe = "worn:" + STEEL
    band = "worn:" + STEEL_M
    # The clean-air duct: a flanged spigot out of the plenum, an elbow, the stack, a rain cowl.
    k.box((0.36, 0.36, 0.02), (-0.26, 0.40, z - 0.008), "steel:" + STEEL_M, (0, 180, 0), bevel=0.004, keep=1)
    for su in (-1, 1):
        for sv in (-1, 1):
            _stud(k, (-0.26 + su * 0.15, 0.40 + sv * 0.15, z - 0.02), (0, 0, -1))
    k.cyl(0.15, 0.03, (-0.26, 0.40, z - 0.03), band, (90, 0, 0), bevel=0, seg=14, keep=1)
    if k.far:
        k.cyl(0.11, STACK_TOP - 0.35, (-0.26, (STACK_TOP + 0.35) / 2, sz_), pipe, bevel=0, seg=10, keep=True)
    else:
        k.tube([(-0.26, 0.40, z + 0.02), (-0.26, 0.40, sz_), (-0.26, STACK_TOP, sz_)], 0.11, pipe, seg=12, bend=0.13, keep=True)
        k.cyl(0.105, 0.004, (-0.26, STACK_TOP - 0.03, sz_), "steel:" + shade(IRON, 0.5), bevel=0, seg=12, keep=1, ao=0.5)
        for y in (0.78, 1.36, 1.96):
            k.cyl(0.14, 0.035, (-0.26, y, sz_), band, bevel=0, seg=12, keep=1)
        k.cyl(0.125, 0.03, (-0.26, STACK_TOP - 0.015, sz_), band, bevel=0, seg=12, keep=False)
        # two straps hold it to the frame
        for y in (TOP + 0.035, 1.02):
            k.box((0.30, 0.03, 0.035), (-0.26, y, sz_ + 0.105), "steel:" + STEEL_D, bevel=0, keep=False)
            for s in (-1, 1):
                k.box((0.03, 0.03, 0.11), (-0.26 + s * 0.135, y, sz_ + 0.15), "steel:" + STEEL_D, bevel=0, keep=False)
        for i in range(3):
            a = math.radians(90 + i * 120)
            k.box((0.018, 0.12, 0.018), (-0.26 + math.cos(a) * 0.115, STACK_TOP + 0.05, sz_ + math.sin(a) * 0.115), band, bevel=0, keep=False)
    k.lathe([(0.18, STACK_TOP + 0.10), (0.18, STACK_TOP + 0.115), (0.03, STACK_TOP + 0.19)], (-0.26, 0, sz_), "worn:" + STEEL_M, seg=12, keep=True)
    if k.far:
        return
    # The rest of the back: two pressed panels, a drain cock over a drip stain.
    k.box((0.50, 0.42, 0.014), (0.25, 0.875, z - 0.006), "panel:" + CREAM_D, (0, 180, 0), bevel=0.005, fit=True, keep=1)
    k.box((0.50, 0.42, 0.014), (0.25, 1.335, z - 0.006), "panel:" + CREAM, (0, 180, 0), bevel=0.005, fit=True, keep=1)
    k.box((0.16, 0.10, 0.012), (0.25, 1.335, z - 0.016), "steel:" + STEEL, (0, 180, 0), bevel=0)  # rating plate
    k.tube([(0.44, 0.25, z), (0.44, 0.25, z - 0.06), (0.44, 0.19, z - 0.06)], 0.014, "steel:" + BRASS, seg=6, bend=0.02, keep=False)
    k.box((0.012, 0.03, 0.06), (0.44, 0.275, z - 0.05), "paint:" + GRAPHITE, bevel=0, keep=False)


def _top(k: Kit) -> None:
    ri, ro, top = SHROUD
    y0 = TOP + 0.02
    seg = 24
    dark = "steel:" + shade(IRON, 0.6)
    if k.far:
        k.lathe([(ro, y0), (ro, top), (ri, top), (ri, top - 0.14)], (0, 0, 0), "paint:" + CREAM_D, seg=36, keep=True, caps=False)
        k.lathe([(0.0, top - 0.14), (ri, top - 0.14)], (0, 0, 0), dark, seg=36, keep=True, caps=False, ao=0.6)
        return
    # The fan's shroud: a spun ring with a rolled lip, open, the rotor inside it.
    # (in four quarters, so the enamel's tile is not squeezed round the whole drum)
    for q in range(4):
        k.lathe([(ro + 0.015, y0), (ro + 0.015, y0 + 0.035), (ro, y0 + 0.05), (ro, top - 0.02), (ro - 0.012, top), (ri + 0.012, top), (ri, top - 0.02), (ri, y0 + 0.06)],
                (0, 0, 0), ("worn:" if q == 2 else "paint:") + CREAM_D, (0, q * 90, 0), seg=seg // 4, keep=True, caps=False, sweep=90.0, size=1.0)
        k.lathe([(ro + 0.004, y0 + 0.135), (ro + 0.004, y0 + 0.185)], (0, 0, 0), "paint:" + TEAL, (0, q * 90, 0), seg=seg // 4, keep=True, caps=False, sweep=90.0, size=1.0)  # clamp band
    k.box((0.14, 0.07, 0.01), (0, y0 + 0.29, ro - 0.002), "steel:" + STEEL, bevel=0, keep=False)
    k.cyl(ri + 0.005, 0.012, (0, y0 + 0.066, 0), dark, bevel=0, seg=seg, keep=True, ao=0.45)
    for i in range(8):
        a = math.radians(22.5 + i * 45)
        _stud(k, (math.cos(a) * (ro + 0.006), y0 + 0.16, math.sin(a) * (ro + 0.006)), (math.cos(a), 0, math.sin(a)))
    # The motor on three struts under the rotor.
    k.cyl(0.13, 0.17, (0, y0 + 0.155, 0), "worn:" + STEEL_M, bevel=0.02, seg=12, keep=1)
    for i in range(3):
        a = 30 + i * 120
        k.push((0, y0 + 0.12, 0), (0, a, 0))
        k.box((0.025, 0.05, ri - 0.10), (0, 0, (ri + 0.10) / 2), "steel:" + STEEL_D, bevel=0, keep=1)
        k.pop()
    # The guard: three rings, slightly domed, on eight spokes, a boss in the middle.
    wire = "steel:" + STEEL
    rings = ((ri + 0.03, top + 0.008), (0.36, top + 0.035), (0.20, top + 0.052))
    _ring(k, rings[0][0], rings[0][1], 0.011, wire, seg if k.near else 12, keep=True)
    _ring(k, rings[1][0], rings[1][1], 0.008, wire, seg if k.near else 12, keep=1)
    _ring(k, rings[2][0], rings[2][1], 0.008, wire, 16, keep=False)
    for i in range(8):
        a = math.radians(i * 45)
        c, s = math.cos(a), math.sin(a)
        pts = [(c * r, y, s * r) for r, y in rings] + [(c * 0.05, top + 0.058, s * 0.05)]
        k.tube(pts, 0.007, wire, seg=4, bend=0.0, keep=(i % 2 == 0) if k.low else True)
    k.cyl(0.065, 0.016, (0, top + 0.06, 0), "steel:" + STEEL_M, bevel=0.004, seg=10, keep=1)
    for i in range(4):  # the guard's clips on the lip
        a = math.radians(45 + i * 90)
        k.box((0.05, 0.03, 0.03), (math.cos(a) * (ri + 0.03), top + 0.008, math.sin(a) * (ri + 0.03)), "steel:" + STEEL_M, (0, -45 - i * 90, 0), bevel=0, keep=False)


def _fan(k: Kit) -> None:
    """The rotor round its own origin, shaft along +Y: a hub with five pitched blades."""
    k.part("Fan")
    blade = "worn:" + STEEL
    if k.far:
        for i in range(5):
            k.push((0, 0, 0), (0, i * 72.0, 0))
            k.prism([(0.05, -0.04), (0.42, -0.10), (0.44, 0.08)], 0.01, (0, 0, 0), blade, (-90, 0, 0), keep=True)
            k.pop()
        return
    k.lathe([(0.10, -0.055), (0.11, -0.045), (0.11, 0.02), (0.085, 0.045), (0.0, 0.055)], (0, 0, 0), "paint:" + GRAPHITE, seg=12, keep=True)
    n = 5
    for i in range(n):
        k.push((0, 0, 0), (0, i * 360.0 / n, 0))
        if k.near:
            shape = [(0.09, -0.05), (0.20, -0.085), (0.36, -0.105), (0.445, -0.085), (0.455, 0.0), (0.44, 0.075), (0.34, 0.085), (0.20, 0.06), (0.09, 0.035)]
        else:
            shape = [(0.09, -0.05), (0.36, -0.105), (0.455, -0.02), (0.42, 0.08), (0.09, 0.035)]
        # the blade lies flat (its drawing's Y along the turn), then pitched round its own length
        k.prism(shape, 0.012, (0, 0, 0), blade, (-90 + 24, 0, 0), keep=True)
        k.pop()


def build(k: Kit) -> None:
    k.part("Scrubber")
    _skid(k)
    _body(k)
    _cassettes(k)
    _back(k)
    _top(k)
    if not k.far:
        _front(k)
    _fan(k)
