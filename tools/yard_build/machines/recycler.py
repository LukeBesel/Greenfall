"""The Recycler (automation/recycler.gd): a twin-shaft shredder on a skid with a small smelter.

Recycler's frame: +Z faces the conveyor feeder, origin on the ground under the shredder housing.
What the game relies on and this keeps: the throat at (0, 1.05, 0.2) with the two drum pivots at
(0, 1.03, 0.0) and (0, 1.03, 0.4); the housing solid 2.1 x 1.05 x 1.8; the smelter (a 0.6 m
cylinder, 1.7 m high) at (-1.55, -0.3) with its peephole at (-2.08, 0.62, -0.3) and the chimney
mouth near y 3.55; the drive motor's solid at (1.35, 0.62, 0.15); the ingot tray at (-2.4, 0.15, 0.3);
the beacon's socket at (0.88, 1.03, -0.72); the sign's stalk at (-0.2, .., -0.8); the hand-feed
plate (1.1 m square) at (-1.75, 0, 1.45).

Parts: `Body` (everything that stands still) and `Drum` (one shredder drum round the origin, its
axis along X; the game mounts it twice, the second turned half round so the cutters mesh).
"""
import math

from kit import *  # noqa: F401,F403
from kit import _rot_to as kit_rot

NAME = "recycler"

TZ = 0.2             # the throat's centre (Recycler.THROAT.z)
DECK = 1.015         # top of the housing's deck plates
PIT = (0.66, 0.48)   # half the pit's opening (x, z)
RIM = (0.90, 0.72)   # half the hopper's mouth
HOP_H = 0.32
KILN = (-1.55, -0.3)
PAD = (-1.75, 1.45)
PAD_HALF = 0.55


def _stud(k: Kit, pos, normal, r=0.014) -> None:
    """A plain bolt head (near only): a quarter of kit.bolt's triangles."""
    if k.near:
        k.cyl(r, r * 0.9, pos, "steel:" + STEEL_M, kit_rot(normal), bevel=0, seg=6, keep=True)


def _studs(k: Kit, centre, du, dv, normal, r=0.014) -> None:
    for su in (-1, 1):
        for sv in (-1, 1):
            _stud(k, tuple(c + su * a + sv * b for c, a, b in zip(centre, du, dv)), normal, r)


def _hazard(k: Kit, size, pos, rot=(0, 0, 0)) -> None:
    """kit.hazard with half the stripes on Low (each stripe is two triangles)."""
    w, h = size
    if k.far:
        return
    k.quad(size, pos, "paint:ffffff@hazard", rot, keep=True, repeat=max(1, round(w / h / (1 if k.near else 2.5))))


def _cutter(k: Kit, x: float, phase: float) -> None:
    """One hooked cutter disc of the drum at `x` (the drum turns anticlockwise in this drawing)."""
    teeth = 4
    pts = []
    step = 2 * math.pi / teeth
    for t in range(teeth):
        a = phase + t * step
        if k.near:
            shape = ((0.168, 0.10), (0.215, 0.55), (0.262, 0.96), (0.176, 1.04), (0.168, 1.32))
        else:
            shape = ((0.168, 0.12), (0.262, 0.96), (0.170, 1.06))
        for r, da in shape:
            pts.append((r * math.cos(a + da), r * math.sin(a + da)))
    k.prism(pts, 0.07, (x, 0, 0), "steel:" + STEEL, (0, 90, 0), keep=True, crease=30.0)


def _drum(k: Kit) -> None:
    k.part("Drum")
    if k.far:
        k.cyl(0.21, 1.3, (0, 0, 0), "steel:" + STEEL_D, (0, 0, 90), bevel=0, seg=14, keep=True)
        return
    k.cyl(0.065, 1.31, (0, 0, 0), "steel:" + STEEL, (0, 0, 90), bevel=0, seg=8, keep=k.near)
    for i in range(7):
        x = -0.495 + i * 0.18  # off centre by a quarter pitch: turned half round, the cutters mesh
        _cutter(k, x, i * 0.55)
        if k.near:
            w, at = (0.106, x + 0.09) if i < 6 else (0.03, x + 0.052)  # the last one is the end collar
            k.cyl(0.125, w, (at, 0, 0), "worn:" + STEEL_M, (0, 0, 90), bevel=0.008, seg=8, keep=True)
    if k.near:
        k.cyl(0.125, 0.10, (-0.60, 0, 0), "worn:" + STEEL_M, (0, 0, 90), bevel=0.008, seg=8, keep=True)
    else:
        k.lathe([(0.125, -0.62), (0.125, 0.62)], (0, 0, 0), "worn:" + STEEL_M, (0, 0, 90), seg=8, keep=True, caps=False)


def _hopper(k: Kit) -> None:
    """Four flared plates round the pit, mitred at the corners, with a rolled lip and hazard band."""
    tilt = math.degrees(math.atan2(RIM[1] - PIT[1], HOP_H))
    slant = math.hypot(HOP_H, RIM[1] - PIT[1])
    plate = "chipped:" + shade(OCHRE, 0.84)
    for yaw in (0, 90, 180, -90):
        along = yaw in (0, 180)
        lo, hi = (PIT[0], RIM[0]) if along else (PIT[1], RIM[1])
        out = (PIT[1] + RIM[1]) / 2 if along else (PIT[0] + RIM[0]) / 2
        s, c = math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
        k.push((s * out, DECK + HOP_H / 2, TZ + c * out), (tilt, yaw, 0))
        k.prism([(-lo - 0.012, -slant / 2), (lo + 0.012, -slant / 2), (hi + 0.02, slant / 2), (-hi - 0.02, slant / 2)], 0.035, (0, 0, 0), plate, keep=True)
        # the wear liner: bare plate, scraped bright
        k.prism([(-lo + 0.01, -slant / 2 + 0.01), (lo - 0.01, -slant / 2 + 0.01), (hi - 0.035, slant / 2 - 0.05), (-hi + 0.035, slant / 2 - 0.05)], 0.012, (0, 0, -0.023), "steel:" + mix(STEEL, STEEL_M, 0.4), keep=True)
        if not k.far:
            k.box((2 * hi + 0.03, 0.05, 0.07), (0, slant / 2, 0.012), "worn:" + STEEL_M, bevel=0, keep=True)
            _hazard(k, (2 * (lo + (hi - lo) * 0.72), 0.085), (0, slant / 2 - 0.08, 0.019))
            n = 3 if along else 2
            for i in range(n):
                x = (i - (n - 1) / 2) * (2 * lo * 0.8 / max(n - 1, 1))
                k.box((0.045, slant * 0.62, 0.035), (x, -slant * 0.17, 0.032), "steel:" + STEEL_D, bevel=0, keep=False)
        k.pop()
    if k.near:  # corner gussets where the plates meet
        for sx in (-1, 1):
            for sz in (-1, 1):
                k.box((0.10, 0.085, 0.10), (sx * (RIM[0] + 0.012), DECK + HOP_H - 0.005, TZ + sz * (RIM[1] + 0.012)), "worn:" + STEEL_M, bevel=0, keep=True)


def _housing(k: Kit) -> None:
    shell = "worn:" + CREAM
    frame = "paint:" + TEAL
    dark = "steel:" + shade(IRON, 0.75)
    # The shell (open on top: the pit is real), corner posts, top rails, a kick band.
    k.box((2.0, 0.86, 1.7), (0, 0.57, 0), shell, bevel=0, keep=True, faces="xzXZ")
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((0.09, 0.88, 0.09), (sx * 0.975, 0.57, sz * 0.825), frame, bevel=0.018, keep=True)
            k.box((0.11, 0.10, 0.11), (sx * 0.975, 0.93, sz * 0.825), "paint:" + ORANGE, bevel=0)
    for sz in (-1, 1):
        k.box((1.90, 0.09, 0.07), (0, 0.945, sz * 0.845), frame, bevel=0.018, keep=True)
        k.box((1.90, 0.10, 0.05), (0, 0.20, sz * 0.84), "steel:" + STEEL_D, bevel=0, keep=1)
    for sx in (-1, 1):
        k.box((0.07, 0.09, 1.60), (sx * 0.995, 0.945, 0), frame, bevel=0.018, keep=True)
        k.box((0.05, 0.10, 1.60), (sx * 0.99, 0.20, 0), "steel:" + STEEL_D, bevel=0, keep=1)
    # Deck plates round the pit, the pit's liner and floor.
    deck = "plate:" + STEEL_M
    k.box((2.0, 0.03, 0.57), (0, 1.0, -0.565), deck, bevel=0, keep=True)
    k.box((2.0, 0.03, 0.17), (0, 1.0, 0.765), deck, bevel=0, keep=True)
    for sx in (-1, 1):
        k.box((0.34, 0.03, 0.96), (sx * 0.83, 1.0, TZ), deck, bevel=0, keep=True)
    if not k.far:
        k.box((1.34, 0.30, 0.02), (0, 0.85, TZ - PIT[1] - 0.01), dark, bevel=0, keep=True, ao=0.75)
        k.box((1.34, 0.30, 0.02), (0, 0.85, TZ + PIT[1] + 0.01), dark, bevel=0, keep=True, ao=0.75)
        for sx in (-1, 1):
            k.box((0.02, 0.30, 0.98), (sx * (PIT[0] + 0.01), 0.85, TZ), dark, bevel=0, keep=True, ao=0.75)
    k.box((1.36, 0.02, 1.0), (0, 0.70 if not k.far else 0.98, TZ), dark, bevel=0, keep=True, ao=0.5)
    if k.far:
        return
    # Front (+Z): ribs, a bolted access door, a louvre, the service marks.
    for x in (-0.30, 0.30):
        k.box((0.06, 0.66, 0.035), (x, 0.58, 0.862), frame, bevel=0)
    k.box((0.50, 0.58, 0.016), (-0.62, 0.57, 0.858), "panel:" + CREAM, bevel=0.005, fit=True, keep=1)
    _studs(k, (-0.62, 0.57, 0.868), (0.215, 0, 0), (0, 0.255, 0), (0, 0, 1), r=0.012)
    if k.near:
        k.handle(0.20, (-0.44, 0.57, 0.866))
    for y in (0.38, 0.76):
        k.cyl(0.016, 0.09, (-0.885, y, 0.868), "steel:" + STEEL_M, seg=6, bevel=0, keep=False)
    k.box((0.20, 0.06, 0.008), (-0.66, 0.74, 0.868), "steel:" + STEEL_D, bevel=0)
    k.quad((0.18, 0.04), (-0.66, 0.74, 0.8725), "paint:fff3d8@label")
    k.vent(0.44, 0.36, (0.0, 0.60, 0.858), "paint:" + CREAM_D, slats=5)
    if k.low:
        for i in range(3):
            k.box((0.42, 0.07, 0.008), (0.0, 0.48 + i * 0.12, 0.862), "paint:" + CREAM_D, (-32, 0, 0), bevel=0, keep=True)
    k.quad((0.40, 0.055), (0.0, 0.33, 0.852), "paint:ffffff@marks")
    # Back (-Z): two pressed panels, a louvre, a grease line along the rail.
    for x in (-0.52, 0.52):
        k.box((0.62, 0.50, 0.014), (x, 0.57, -0.857), "panel:" + CREAM_D, (0, 180, 0), bevel=0.005, fit=True, keep=1)
    k.vent(0.26, 0.30, (0.0, 0.60, -0.858), "paint:" + CREAM_D, (0, 180, 0), slats=4)
    if k.low:
        for i in range(2):
            k.box((0.25, 0.09, 0.008), (0.0, 0.52 + i * 0.15, -0.862), "paint:" + CREAM_D, (32, 0, 0), bevel=0, keep=True)
    k.tube([(-0.80, 0.84, -0.875), (0.70, 0.84, -0.875), (0.70, 0.84, -0.80)], 0.012, "steel:" + COPPER, seg=5, bend=0.02, keep=False)
    # The drum shafts' bearing blocks on the deck, either end (the shafts run on into the gearbox).
    for sx in (-1, 1):
        for z in (TZ - 0.2, TZ + 0.2):
            k.box((0.16, 0.15, 0.17), (sx * 0.80, DECK + 0.07, z), "worn:" + STEEL_M, bevel=0, keep=1)
            k.cyl(0.062, 0.20, (sx * 0.90, 1.03, z), "steel:" + STEEL, (0, 0, 90), bevel=0, seg=8, keep=False)


def _drive(k: Kit) -> None:
    """On the +X end: gearbox over the shafts, the reduction case down the end wall, the motor."""
    cast = "worn:" + STEEL_M
    k.box((0.30, 0.44, 0.66), (1.10, 1.08, TZ), cast, bevel=0.045, keep=True)
    k.box((0.085, 0.84, 0.50), (1.042, 0.80, 0.15), "paint:" + NAVY, bevel=0.03, keep=1)
    if not k.far:
        k.box((0.02, 0.30, 0.52), (1.258, 1.08, TZ), "panel:" + STEEL_M, bevel=0, fit=True, keep=1)
        _studs(k, (1.27, 1.08, TZ), (0, 0.12, 0), (0, 0, 0.22), (1, 0, 0))
        k.cyl(0.035, 0.05, (1.10, 1.32, TZ + 0.2), "steel:" + BRASS, seg=8, bevel=0)  # oil filler
        k.box((0.10, 0.13, 0.012), (1.10, 1.02, TZ + 0.336), "steel:" + STEEL, bevel=0)  # sight glass
        k.quad((0.07, 0.10), (1.10, 1.02, TZ + 0.3425), "paint:" + shade(OCHRE, 0.55))
    # Motor: finned barrel, end bells, fan cowl, terminal box, on a shelf with two legs.
    mx, my, mz = 1.32, 0.62, 0.15
    k.cyl(0.20, 0.42, (mx, my, mz), "paint:" + ORANGE, (0, 0, 90), bevel=0.02, seg=14, keep=True)
    if not k.far:
        for i in range(5):
            k.cyl(0.226, 0.024, (mx - 0.15 + i * 0.075, my, mz), "paint:" + shade(ORANGE, 0.8), (0, 0, 90), bevel=0, seg=14, keep=False)
        k.cyl(0.205, 0.07, (mx - 0.235, my, mz), "steel:" + STEEL_D, (0, 0, 90), bevel=0, seg=14, keep=1)
        k.cyl(0.215, 0.13, (mx + 0.265, my, mz), "worn:" + STEEL_D, (0, 0, 90), bevel=0.03, seg=14, keep=1)
        k.cyl(0.13, 0.012, (mx + 0.333, my, mz), "perf:" + STEEL_D, (0, 0, 90), bevel=0, seg=14, keep=False)
        k.box((0.17, 0.12, 0.09), (mx - 0.02, my + 0.03, mz + 0.235), "steel:" + STEEL_D, bevel=0.018)
        k.box((0.13, 0.05, 0.012), (mx + 0.02, my + 0.13, mz + 0.185), "steel:" + STEEL, (-40, 0, 0), bevel=0)  # rating plate
    k.box((0.56, 0.05, 0.46), (1.33, 0.375, mz), "worn:" + STEEL_M, bevel=0.012, keep=1)
    if not k.far:
        for sz in (-1, 1):
            k.box((0.40, 0.05, 0.07), (mx, 0.42, mz + sz * 0.15), "steel:" + GRAPHITE, bevel=0)
            k.box((0.06, 0.36, 0.06), (1.57, 0.18, mz + sz * 0.19), "worn:" + STEEL_M, bevel=0, keep=1)
            k.box((0.13, 0.025, 0.13), (1.57, 0.0125, mz + sz * 0.19), "steel:" + GRAPHITE, bevel=0)
            k.prism([(0, 0), (0.26, 0.20), (0, 0.20)], 0.02, (1.085, 0.15, mz + sz * 0.21), "steel:" + STEEL_D)


def _smelter(k: Kit) -> None:
    kx, kz = KILN
    hot = "rusty:" + CREAM_D
    soot = "rusty:" + mix(GRAPHITE, RUST, 0.25)
    band = "worn:" + STEEL_M
    seg = 18
    k.lathe([(0.585, 0.14), (0.585, 0.25), (0.545, 0.29), (0.50, 1.46), (0.47, 1.52), (0.27, 1.74), (0.27, 1.80)], (kx, 0, kz), hot, seg=seg, keep=True)
    k.lathe([(0.472, 1.52), (0.27, 1.74), (0.27, 1.80)], (kx, 0.004, kz), soot, seg=seg, keep=True, caps=False)
    for y, r in ((0.52, 0.536), (1.02, 0.517), (1.44, 0.501)):
        k.cyl(r + 0.022, 0.075, (kx, y, kz), "paint:" + TEAL, bevel=0, seg=seg, keep=True)
    if not k.far:
        for i in range(6):  # the top band's clamp bolts
            a = math.radians(30 + i * 60)
            _stud(k, (kx + math.cos(a) * 0.527, 1.44, kz + math.sin(a) * 0.527), (math.cos(a), 0, math.sin(a)), r=0.017)
    # Chimney: a collar, three flanged lengths, a rain hat on stays.
    k.cyl(0.215, 0.14, (kx, 1.86, kz), band, bevel=0.02, seg=12, keep=1)
    k.cyl(0.165, 1.86, (kx, 2.80, kz), "worn:" + STEEL, bevel=0, seg=12, keep=True)
    if not k.far:
        for y in (2.36, 3.04, 3.70):
            k.cyl(0.20, 0.05, (kx, y, kz), band, bevel=0, seg=12, keep=1)
        for i in range(3):
            a = math.radians(30 + i * 120)
            cx, cz = math.cos(a), math.sin(a)
            k.box((0.02, 0.16, 0.02), (kx + cx * 0.175, 3.79, kz + cz * 0.175), band, bevel=0, keep=False)
            k.tube([(kx + cx * 0.19, 2.36, kz + cz * 0.19), (kx + cx * 0.44, 1.60, kz + cz * 0.44)], 0.011, "steel:" + STEEL_M, seg=5, keep=False)
    k.lathe([(0.30, 3.84), (0.30, 3.865), (0.04, 3.98)], (kx, 0, kz), "worn:" + STEEL_M, seg=12, keep=True)
    if k.far:
        return
    # The fire door round the peephole (the game's glowing window sits in this frame), facing -X.
    cast = "worn:" + STEEL_M
    for sy in (-1, 1):
        k.box((0.115, 0.07, 0.50), (-2.078, 0.62 + sy * 0.155, kz), cast, bevel=0, keep=1)
    for sz in (-1, 1):
        k.box((0.115, 0.38, 0.08), (-2.078, 0.62, kz + sz * 0.21), cast, bevel=0, keep=1)
    _studs(k, (-2.137, 0.62, kz), (0, 0.155, 0), (0, 0, 0.21), (-1, 0, 0), r=0.016)
    for y in (0.50, 0.74):
        k.cyl(0.02, 0.09, (-2.10, y, kz - 0.265), "steel:" + STEEL_M, seg=6, bevel=0, keep=False)
    if k.near:
        k.handle(0.16, (-2.137, 0.62, kz + 0.225), "steel:" + STEEL, (0, -90, 0), stand=0.05)
    # The blower duct from the shredder's back deck over into the smelter's shoulder.
    k.cyl(0.115, 0.06, (-0.72, DECK + 0.03, -0.60), band, bevel=0, seg=10, keep=1)
    k.tube([(-0.72, DECK, -0.60), (-0.72, 1.56, -0.60), (-1.02, 1.74, -0.46), (-1.30, 1.60, -0.36)], 0.085, "worn:" + STEEL, seg=8, bend=0.14, keep=True)
    k.cyl(0.105, 0.05, (-0.72, 1.36, -0.60), band, bevel=0, seg=10)
    # The ingot chute and tray.
    k.box((0.17, 0.016, 0.60), (-2.27, 0.315, -0.01), "steel:" + STEEL_M, (24.5, -29.7, 0), bevel=0, keep=1)
    k.push((-2.27, 0.315, -0.01), (24.5, -29.7, 0))
    for sx in (-1, 1):
        k.box((0.014, 0.05, 0.60), (sx * 0.085, 0.022, 0), "steel:" + STEEL_M, bevel=0)
    k.pop()
    k.box((0.03, 0.26, 0.03), (-2.20, 0.27, -0.10), "steel:" + STEEL_D, bevel=0)
    tx, ty, tz = -2.4, 0.14, 0.3
    k.box((0.52, 0.03, 0.40), (tx, ty + 0.015, tz), "worn:" + STEEL_M, bevel=0, keep=1)
    for s in (-1, 1):
        k.box((0.52, 0.12, 0.035), (tx, ty + 0.06, tz + s * 0.19), "worn:" + STEEL_M, bevel=0, keep=1)
        k.box((0.035, 0.12, 0.40), (tx + s * 0.25, ty + 0.06, tz), "worn:" + STEEL_M, bevel=0, keep=1)


def _controls(k: Kit) -> None:
    # The starter cabinet on the front, right of the louvre: three pilot lamps, an isolator, conduit.
    k.box((0.42, 0.55, 0.18), (0.62, 0.60, 0.95), "worn:" + CREAM_D, bevel=0.03, keep=1)
    k.box((0.36, 0.47, 0.012), (0.62, 0.60, 1.043), "panel:" + NAVY, bevel=0, fit=True, keep=1)
    k.box((0.34, 0.09, 0.014), (0.62, 0.745, 1.05), "rubber:" + shade(IRON, 0.8), bevel=0, keep=1)
    for i, c in enumerate((WARM, AMBER, "ffb060")):
        k.lamp((0.055, 0.045, 0.012), (0.52 + i * 0.10, 0.745, 1.058), "pilot:" + c, keep=1)
    k.cyl(0.045, 0.03, (0.62, 0.55, 1.055), "steel:" + STEEL_D, (90, 0, 0), bevel=0, seg=10)
    k.box((0.022, 0.085, 0.03), (0.62, 0.55, 1.075), "paint:" + ORANGE, (0, 0, 30), bevel=0)
    k.quad((0.05, 0.05), (0.75, 0.43, 1.051), "paint:ffffff@dot")
    if k.near:
        k.handle(0.14, (0.455, 0.55, 1.049), stand=0.03, r=0.008)
    k.tube([(0.76, 0.33, 0.95), (0.76, 0.20, 0.95), (1.15, 0.20, 0.95), (1.30, 0.20, 0.60), (1.30, 0.40, 0.42)], 0.02, "steel:" + STEEL_M, seg=6, bend=0.05, keep=False)
    k.tube([(0.50, 0.33, 0.95), (0.50, 0.19, 0.99), (-0.30, 0.165, 1.0), (-1.0, 0.165, 0.92), (-1.25, 0.165, 0.45)], 0.014, "rubber:" + RUBBER, seg=5, bend=0.06, keep=False)
    # The beacon's socket on the back deck and the sign's stalk.
    k.cyl(0.10, 0.05, (0.88, DECK + 0.02, -0.72), "steel:" + GRAPHITE, bevel=0.012, seg=12, keep=1)
    for x in (-0.12, 0.12):
        k.box((0.05, 0.62, 0.05), (-0.2 + x, 1.31, -0.8), "paint:" + TEAL, bevel=0.012, keep=1)
    k.box((0.30, 0.035, 0.035), (-0.2, 1.50, -0.8), "paint:" + TEAL, bevel=0, keep=1)
    k.push((-0.2, 1.50, -0.735), (28, 0, 0))
    k.box((0.20, 0.11, 0.09), (0, 0, 0), "worn:" + STEEL_M, bevel=0.02, keep=1)
    k.lamp((0.16, 0.075, 0.012), (0, 0, 0.047), "lamp:" + LAMP, keep=1)
    k.pop()
    k.box((0.36, 0.04, 0.09), (-0.2, DECK + 0.02, -0.8), "steel:" + STEEL_D, bevel=0)


def _skid(k: Kit) -> None:
    # Skid: tread deck on two long runners and three cross beams, lifting eyes at the corners.
    k.box((3.9, 0.05, 2.1), (-0.7, 0.115, 0), "tread:" + STEEL, bevel=0.01, keep=True)
    if k.far:
        k.box((PAD_HALF * 2, 0.08, PAD_HALF * 2), (PAD[0], 0.04, PAD[1]), "tread:" + STEEL_D, bevel=0, keep=True)
        return
    for sz in (-1, 1):
        k.box((3.94, 0.10, 0.14), (-0.7, 0.05, sz * 0.985), "steel:" + GRAPHITE, bevel=0.02, keep=True)
    for x in (-2.57, -1.0, 1.17):
        k.box((0.16, 0.10, 2.0), (x, 0.05, 0), "steel:" + GRAPHITE, bevel=0, keep=1)
    for sx, x in ((-1, -2.55), (1, 1.15)):
        for sz in (-1, 1):
            k.box((0.05, 0.13, 0.13), (x, 0.20, sz * 0.96), "worn:" + STEEL_M, bevel=0, keep=False)
            k.cyl(0.03, 0.06, (x, 0.215, sz * 0.96), "steel:" + shade(IRON, 0.7), (0, 0, 90), bevel=0, seg=8)
    # The hand-feed plate: tread plate in a hazard frame, an arrow toward the machine.
    px, pz = PAD
    k.box((PAD_HALF * 2, 0.08, PAD_HALF * 2), (px, 0.04, pz), "tread:" + STEEL_D, bevel=0.018, keep=True)
    for side in range(4):
        k.push((px, 0.081, pz), (0, side * 90, 0))
        _hazard(k, (PAD_HALF * 2 - 0.04, 0.09), (0, 0, PAD_HALF - 0.065), (-90, 0, 0))
        k.pop()
    k.prism([(-0.07, -0.20), (0.07, -0.20), (0.07, 0.02), (0.18, 0.02), (0, 0.22), (-0.18, 0.02), (-0.07, 0.02)], 0.008, (px, 0.083, pz), "paint:" + CREAM, (-90, 0, 0), keep=1)
    # Someone works here: a bucket of swarf, a rake leaning on the housing, spare cutters on the deck.
    k.lathe([(0.105, 0.14), (0.135, 0.40), (0.142, 0.40), (0.142, 0.415)], (-0.72, 0, 0.94), "chipped:" + GREEN_L, seg=12, caps=False, keep=1)
    k.cyl(0.128, 0.02, (-0.72, 0.37, 0.94), "rust:" + RUST, bevel=0, seg=12)
    k.tube([(-0.855, 0.39, 0.94), (-0.80, 0.50, 0.94), (-0.64, 0.50, 0.94), (-0.585, 0.39, 0.94)], 0.007, "steel:" + STEEL, seg=5, bend=0.05, keep=False)
    k.tube([(0.80, 0.14, -1.0), (0.86, 1.28, -0.895)], 0.016, "wood:" + WOODC, seg=6, keep=1)
    k.box((0.26, 0.02, 0.07), (0.80, 0.155, -1.0), "worn:" + STEEL_M, (0, 8, 0), bevel=0)
    for i in range(3):
        k.cyl(0.16, 0.05, (0.30 + i * 0.012, 0.165 + i * 0.052, -0.955 + (i % 2) * 0.012), "rust:" + mix(RUST, STEEL, 0.4), (0, i * 23, 0), bevel=0, seg=10, keep=1 if i == 0 else False)




def build(k: Kit) -> None:
    k.part("Body")
    _skid(k)
    _housing(k)
    _hopper(k)
    _drive(k)
    _smelter(k)
    if not k.far:
        _controls(k)
    _drum(k)
