"""The Telescope (automation/telescope.gd): a small settlers' field observatory.

The model's frame: origin on the ground under the dome's centre, the door faces +Z.
What the game relies on and this keeps: the drum (1.65 m radius) on a 2.3 m pad, 3.1 m high in
all, inside the game's solid (a cylinder, radius 1.75, 3.2 m high); the door at z 1.6 with the
"OBSERVATORY" label at (0, 1.3, 1.74); the dome's turning centre at (0, 1.53, 0); the two dome
halves hinged at (-1.6, 1.53, 0) and (1.6, 1.53, 0), which swing 16 degrees outward and slide
0.32 m along the hinge rails when the telescope is used; the tube's pivot at (0, 1.7, 0), the tube
along Z with its objective at -Z, tilted 25 to 57 degrees and lifted 0.35 m; the entrance step at
(0, 0, 2.45) with a post either side at x +-0.75; the equipment cabinet at yaw -55 and the crates
at yaw 130.

Parts:
  `Body`     everything that stands still: pad, drum, door, cornice and gutter, ladder, cabinet,
             rain barrel, mast lamp, the floor and the fixed pier inside.
  `DomeRing` the ring the dome stands on, round the dome's centre; it turns with the dome and
             carries the two hinge rails.
  `Shell`    ONE dome half, round its hinge (the half on the -X side; the game mounts it twice,
             the second turned half round).
  `Lift`     the fork and the inner column, round the tube's pivot: rises with the tube, does not tilt.
  `Tube`     the refractor with its finder, focuser and balance weight, round its pivot.
"""
import math

from kit import *  # noqa: F401,F403
from kit import _rot_to as kit_rot

NAME = "telescope"
SEED = 11

PAD_R = 2.30
PAD_Y = 0.18          # the pad's top
WALL_R = 1.65
WALL_IN = 1.57
WALL_TOP = 1.41
CORNICE_TOP = 1.47    # the fixed track; the turning ring fills 1.47 to 1.53
DOME_Y = 1.53
DOME_R = 1.60
SKIRT = 0.16          # the dome's upright skirt before it curves
PIVOT_Y = 1.70
PIER_TOP = 0.70

IRONC = shade(IRON, 0.85)
WALLC = shade(mix(TEAL, GREEN_L, 0.45), 0.96)
DOMEC = "e8e1d1"
GLASS = "steel:141d26"


def pol(yaw: float, r: float, y: float = 0.0) -> tuple:
    a = math.radians(yaw)
    return (math.sin(a) * r, y, math.cos(a) * r)


def _stud(k: Kit, pos, normal, r=0.016) -> None:
    """A plain rivet head (near only)."""
    if k.near:
        k.lathe([(r, 0.0), (r * 0.7, r * 0.7), (0.0, r * 0.8)], pos, "steel:" + STEEL_M, kit_rot(normal), seg=5, keep=True, caps=False, crease=80)


def _air(k: Kit, n: int = 1) -> None:
    """The last `n` pieces are sleeves round something else: they cast no contact shade on it."""
    for c in k._part.chunks[-n:]:
        c.obb = None


def _arc(k: Kit, yaw0: float, yaw1: float, profile, mat: str, seg: int, **kw) -> None:
    """A lathe over the yaws yaw0..yaw1 (degrees from +Z towards +X)."""
    k.lathe(profile, (0, 0, 0), mat, (0, yaw1 - 90.0, 0), seg=seg, sweep=yaw1 - yaw0, keep=True, **kw)


# --- the fixed building --------------------------------------------------------------------------

def _pad(k: Kit) -> None:
    conc = "concrete:b4afa5"
    k.lathe([(PAD_R, 0.0), (PAD_R, PAD_Y - 0.035), (PAD_R - 0.035, PAD_Y), (0.0, PAD_Y)], (0, 0, 0), conc, seg=28, keep=True, caps=False)
    if k.far:
        return
    # the floor inside (seen when the dome is open): worn plate
    k.lathe([(WALL_IN, PAD_Y + 0.012), (0.0, PAD_Y + 0.012)], (0, 0, 0), "plate:" + STEEL_D, seg=20, keep=True, caps=False, ao=0.7)
    # entrance step with a tread plate
    k.box((1.30, 0.10, 0.62), (0, 0.05, 2.45), conc, bevel=0.02, keep=True)
    k.box((1.10, 0.012, 0.44), (0, 0.105, 2.45), "tread:" + STEEL_D, bevel=0, keep=1)
    k.box((0.86, 0.012, 0.50), (0, PAD_Y + 0.004, 1.98), "tread:" + STEEL_D, bevel=0, keep=1)
    # anchor bolts round the drum's base flange
    for i in range(12):
        _stud(k, pol(15 + i * 30, WALL_R + 0.075, PAD_Y + 0.03), (0, 1, 0), r=0.022)


def _wall(k: Kit) -> None:
    prof = [(WALL_R, PAD_Y), (WALL_R, WALL_TOP), (WALL_IN, WALL_TOP), (WALL_IN, PAD_Y)]
    if k.near:
        # twelve rolled sheets, no two quite the same paint; two went rusty, one is a cream replacement
        looks = {3: "chipped:" + shade(WALLC, 0.9), 8: "worn:" + mix(WALLC, RUST, 0.3), 5: "worn:" + CREAM_D, 10: "chipped:" + shade(WALLC, 1.1), 0: "paint:" + WALLC, 1: "paint:" + shade(WALLC, 1.06)}
        for i in range(12):
            mat = looks.get(i, "worn:" + shade(WALLC, 1.0 + 0.1 * ((i * 5) % 4) / 3.0))
            _arc(k, i * 30.0, i * 30.0 + 30.0, prof[:2], mat, 3, caps=False)
        k.lathe(prof[1:], (0, 0, 0), "steel:" + IRONC, seg=30, keep=True, caps=False, ao=0.7)
    else:
        k.lathe(prof if k.low else prof[:2], (0, 0, 0), "worn:" + shade(WALLC, 1.05), seg=34 if k.low else 30, keep=True, caps=False)
    if k.far:
        return
    # base flange, a belt at half height, lap strips with rivets over every joint
    k.lathe([(WALL_R + 0.11, PAD_Y), (WALL_R + 0.11, PAD_Y + 0.025), (WALL_R + 0.025, PAD_Y + 0.04), (WALL_R + 0.025, PAD_Y + 0.14), (WALL_R, PAD_Y + 0.15)],
        (0, 0, 0), "steel:" + STEEL_D, seg=30 if k.near else 26, keep=True, caps=False)
    k.lathe([(WALL_R, 0.76), (WALL_R + 0.02, 0.77), (WALL_R + 0.02, 0.83), (WALL_R, 0.84)], (0, 0, 0), "worn:" + shade(WALLC, 0.72), seg=30, keep=k.near, caps=False)
    if k.near:
        for i in range(12):
            yaw = i * 30.0
            if abs(((yaw + 180) % 360) - 180) < 20:  # the door is here
                continue
            x, _, z = pol(yaw, WALL_R + 0.006)
            k.box((0.085, WALL_TOP - PAD_Y - 0.16, 0.014), (x, (WALL_TOP + PAD_Y + 0.14) / 2, z), "worn:" + shade(WALLC, 0.8), (0, yaw, 0), bevel=0, keep=True, faces="xXZ")
            for y in (0.36, 0.60, 1.02, 1.26):
                _stud(k, pol(yaw, WALL_R + 0.016, y), pol(yaw, 1.0))
    # two portholes either side of the door: a bolted ring, warm light behind the glass
    for s in (-1, 1):
        yaw = s * 42.0
        k.push((0, 0, 0), (0, yaw, 0))
        k.cyl(0.165, 0.05, (0, 0.98, WALL_R + 0.005), "steel:" + STEEL_D, (90, 0, 0), bevel=0.012, seg=12, keep=1)
        k.lathe([(0.118, 0.0), (0.0, 0.0)], (0, 0.98, WALL_R + 0.032), "lamp:" + WARM, (90, 0, 0), seg=12, keep=1, caps=False, size=0.3)
        if k.near:
            k.box((0.24, 0.016, 0.012), (0, 0.98, WALL_R + 0.036), "steel:" + STEEL_D, bevel=0, keep=True)
            k.box((0.016, 0.24, 0.012), (0, 0.98, WALL_R + 0.036), "steel:" + STEEL_D, bevel=0, keep=True)
            for j in range(4):
                a = math.radians(j * 90 + 45)
                _stud(k, (math.cos(a) * 0.142, 0.98 + math.sin(a) * 0.142, WALL_R + 0.03), (0, 0, 1), r=0.011)
        k.pop()


def _cornice(k: Kit) -> None:
    dark = "steel:" + GRAPHITE
    if k.far:
        k.lathe([(WALL_R + 0.02, WALL_TOP - 0.1), (WALL_R + 0.19, WALL_TOP - 0.05), (WALL_R + 0.19, CORNICE_TOP), (WALL_IN, CORNICE_TOP)], (0, 0, 0), dark, seg=30, keep=True, caps=False)
        return
    # the fixed track the dome turns on
    k.lathe([(WALL_R + 0.01, WALL_TOP - 0.06), (WALL_R + 0.07, WALL_TOP - 0.02), (WALL_R + 0.07, CORNICE_TOP), (WALL_IN - 0.05, CORNICE_TOP), (WALL_IN - 0.05, WALL_TOP - 0.04)][0 if k.near else 1:],
        (0, 0, 0), dark, seg=36 if k.near else 30, keep=True, caps=False)
    # rain gutter: a trough hung under the track's edge
    g0 = WALL_R + 0.07
    if k.near:
        gut = [(g0, 1.37), (g0 + 0.035, 1.335), (g0 + 0.10, 1.335), (g0 + 0.135, 1.37), (g0 + 0.135, 1.445), (g0 + 0.115, 1.445), (g0 + 0.115, 1.39), (g0, 1.39)]
    else:
        gut = [(g0, 1.36), (g0 + 0.03, 1.335), (g0 + 0.135, 1.335), (g0 + 0.135, 1.445), (g0, 1.40)]
    k.lathe(gut, (0, 0, 0), "worn:" + CREAM, seg=34 if k.near else 30, keep=True, caps=False)
    if k.near:
        for i in range(8):
            yaw = 22.5 + i * 45.0
            x, _, z = pol(yaw, g0 + 0.07)
            k.box((0.03, 0.014, 0.17), (x, 1.452, z), "steel:" + STEEL_D, (0, yaw, 0), bevel=0, keep=True)
    # the downpipe into the rain barrel
    by = 149.0
    top = pol(by, g0 + 0.07, 1.34)
    k.tube([top, pol(by, g0 + 0.07, 1.22), pol(by, WALL_R + 0.07, 1.08), pol(by, WALL_R + 0.07, 0.98), pol(by, 1.98, 0.90), pol(by, 1.98, 0.84)],
        0.04, "worn:" + CREAM, seg=6, bend=0.05, keep=1)
    k.box((0.11, 0.03, 0.05), pol(by, WALL_R + 0.04, 1.04), "steel:" + STEEL_D, (0, by, 0), bevel=0, keep=False)
    # the barrel: an old drum with two rolled hoops, open, on a timber
    bx, _, bz = pol(by, 2.0)
    k.box((0.50, 0.05, 0.12), (bx, PAD_Y + 0.025, bz - 0.13), "wood:" + WOODC, (0, by, 0), bevel=0.008, keep=False)
    k.box((0.50, 0.05, 0.12), (bx, PAD_Y + 0.025, bz + 0.13), "wood:" + WOODC, (0, by, 0), bevel=0.008, keep=False)
    y0 = PAD_Y + 0.05
    k.lathe([(0.24, y0), (0.24, y0 + 0.20), (0.253, y0 + 0.225), (0.24, y0 + 0.25), (0.24, y0 + 0.42),
        (0.253, y0 + 0.445), (0.24, y0 + 0.47), (0.24, y0 + 0.67), (0.222, y0 + 0.67), (0.222, y0 + 0.60), (0.0, y0 + 0.60)],
        (bx, 0, bz), "rusty:" + mix(NAVY, TEAL_D, 0.5), seg=12, keep=True, caps=False)


def _door(k: Kit) -> None:
    frame = "paint:" + GRAPHITE
    # the portal: a flat frame let into the round wall
    if k.far:
        k.box((0.98, 1.06, 0.22), (0, 0.71, 1.63), frame, bevel=0, keep=True)
        k.box((0.74, 0.94, 0.02), (0, 0.70, 1.745), "worn:" + CREAM, bevel=0, keep=True, faces="Z")
        return
    for sx in (-1, 1):
        k.box((0.11, 1.06, 0.24), (sx * 0.435, 0.71, 1.62), frame, bevel=0.018, keep=True)
    k.box((0.98, 0.10, 0.24), (0, 1.19, 1.62), frame, bevel=0.018, keep=True)
    k.box((0.98, 0.035, 0.28), (0, PAD_Y + 0.017, 1.63), "steel:" + STEEL_M, bevel=0.006, keep=1)
    k.box((0.78, 0.98, 0.04), (0, 0.69, 1.50), "steel:" + IRONC, bevel=0, keep=True, faces="zZ")  # behind the leaf
    # the leaf: cream enamel, a pressed lower panel, a small window, one orange band
    k.box((0.75, 0.95, 0.045), (0, 0.685, 1.70), "worn:" + CREAM, bevel=0.012, keep=True)
    k.box((0.60, 0.36, 0.012), (0, 0.44, 1.727), "panel:" + CREAM_D, bevel=0.004, fit=True, keep=1)
    k.box((0.75, 0.05, 0.012), (0, 0.675, 1.727), "paint:" + ORANGE, bevel=0, keep=1)
    k.box((0.36, 0.26, 0.02), (-0.08, 0.91, 1.725), "steel:" + STEEL_D, bevel=0, keep=1)
    k.box((0.30, 0.20, 0.012), (-0.08, 0.91, 1.733), GLASS, bevel=0, keep=1, faces="Z")
    k.box((0.70, 0.09, 0.008), (0, 0.265, 1.727), "steel:" + STEEL_M, bevel=0, keep=False)  # kick plate
    if k.near:
        for sx in (-1, 1):
            for sy in (-1, 1):
                _stud(k, (-0.08 + sx * 0.165, 0.91 + sy * 0.115, 1.735), (0, 0, 1), r=0.009)
        k.handle(0.22, (0.29, 0.72, 1.724), r=0.012)
        k.box((0.07, 0.30, 0.008), (0.29, 0.72, 1.725), "steel:" + STEEL_M, bevel=0, keep=True)
        for y in (0.36, 1.02):
            k.cyl(0.02, 0.13, (-0.385, y, 1.735), "steel:" + STEEL_M, seg=6, bevel=0, keep=True)
    # the sign board over the door (the game's label hangs 1 cm in front of it)
    k.box((0.90, 0.17, 0.05), (0, 1.30, 1.703), "paint:" + NAVY, bevel=0.012, keep=1)
    if k.near:
        for sx in (-1, 1):
            _stud(k, (sx * 0.41, 1.30, 1.73), (0, 0, 1), r=0.011)
    # a caged bulkhead lamp beside the door
    k.push((0, 0, 0), (0, 24, 0))
    k.box((0.13, 0.20, 0.06), (0, 1.10, WALL_R + 0.03), "steel:" + STEEL_D, bevel=0.012, keep=1)
    k.lamp((0.085, 0.15, 0.05), (0, 1.10, WALL_R + 0.075), "lamp:" + WARM, keep=1)
    if k.near:
        for y in (1.05, 1.10, 1.15):
            k.box((0.105, 0.008, 0.062), (0, y, WALL_R + 0.078), "steel:" + STEEL_D, bevel=0, keep=True)
        k.tube([(0, 1.20, WALL_R + 0.03), (0, WALL_TOP - 0.07, WALL_R + 0.03)], 0.012, "steel:" + STEEL_M, seg=5, keep=True)
    k.pop()
    # two path posts at the step, each with a small warm lamp
    for sx in (-1, 1):
        k.cyl(0.07, 0.03, (sx * 0.75, 0.015, 2.40), "steel:" + STEEL_D, seg=8, bevel=0, keep=False)
        k.cyl(0.035, 0.62, (sx * 0.75, 0.31, 2.40), "worn:" + TEAL, seg=8, bevel=0, keep=True)
        k.cyl(0.05, 0.035, (sx * 0.75, 0.615, 2.40), "steel:" + STEEL_D, seg=8, bevel=0, keep=1)
        k.lathe([(0.04, 0.63), (0.04, 0.685), (0.0, 0.70)], (sx * 0.75, 0, 2.40), "lamp:" + WARM, seg=8, keep=True, caps=False, size=0.4)


def _annex(k: Kit) -> None:
    """The equipment cabinet at yaw -55: its own skid, a louvre, a roof cowl, an amber pilot lamp."""
    k.push((0, 0, 0), (0, -55, 0))
    cz = 2.0
    if k.far:
        k.box((0.64, 0.92, 0.48), (0, PAD_Y + 0.46, cz), "worn:" + CREAM, bevel=0, keep=True)
        k.box((0.70, 0.06, 0.54), (0, PAD_Y + 0.95, cz), "paint:" + TEAL, bevel=0, keep=True)
        k.pop()
        return
    for sx in (-1, 1):
        k.box((0.07, 0.06, 0.50), (sx * 0.24, PAD_Y + 0.03, cz), "steel:" + STEEL_D, bevel=0, keep=False)
    k.box((0.64, 0.84, 0.46), (0, PAD_Y + 0.48, cz), "worn:" + CREAM, bevel=0.025, keep=True)
    # the roof: a teal cap that overhangs, sloped to shed rain
    k.box((0.72, 0.05, 0.56), (0, PAD_Y + 0.925, cz + 0.01), "paint:" + TEAL, (4, 0, 0), bevel=0.014, keep=True)
    # the door on the outer face: louvre, handle, hinges, the pilot lamp over it
    f = cz + 0.23
    k.box((0.54, 0.70, 0.014), (0, PAD_Y + 0.45, f + 0.005), "panel:" + CREAM_D, bevel=0.004, fit=True, keep=1)
    k.vent(0.36, 0.22, (-0.03, PAD_Y + 0.33, f + 0.018), "paint:" + CREAM_D, slats=5)
    k.box((0.20, 0.11, 0.02), (-0.11, PAD_Y + 0.66, f + 0.016), "rubber:" + IRONC, bevel=0, keep=1)
    k.lathe([(0.034, 0.0), (0.028, 0.02), (0.0, 0.028)], (-0.155, PAD_Y + 0.66, f + 0.026), "pilot:" + AMBER, (90, 0, 0), seg=8, keep=True, caps=False, size=0.4)
    if k.near:
        k.cyl(0.03, 0.012, (-0.07, PAD_Y + 0.66, f + 0.03), "steel:" + STEEL, (90, 0, 0), seg=8, bevel=0.003, keep=True)
        k.handle(0.18, (0.21, PAD_Y + 0.50, f + 0.012))
        for y in (0.22, 0.70):
            k.cyl(0.014, 0.09, (-0.285, PAD_Y + y, f + 0.012), "steel:" + STEEL_M, seg=6, bevel=0, keep=True)
        k.quad((0.13, 0.03), (0.12, PAD_Y + 0.66, f + 0.013), "paint:fff3d8@label")
    # side louvre (towards the door) and a mushroom cowl on the roof
    k.box((0.012, 0.56, 0.34), (0.324, PAD_Y + 0.48, cz), "panel:" + CREAM_D, bevel=0, fit=True, keep=False)
    k.cyl(0.05, 0.14, (0.16, PAD_Y + 1.01, cz - 0.05), "steel:" + STEEL_M, seg=8, bevel=0, keep=1)
    k.lathe([(0.105, PAD_Y + 1.07), (0.105, PAD_Y + 1.09), (0.05, PAD_Y + 1.135), (0.0, PAD_Y + 1.14)], (0.16, 0, cz - 0.05), "worn:" + TEAL, seg=10, keep=1, size=0.5)
    # conduit from the cabinet's back up and into the drum; the supply lead along the pad
    k.tube([(-0.16, PAD_Y + 0.93, cz - 0.12), (-0.16, PAD_Y + 1.10, cz - 0.12), (-0.16, PAD_Y + 1.10, WALL_R - 0.02)], 0.032, "steel:" + STEEL_M, seg=6, bend=0.06, keep=1)
    k.cyl(0.055, 0.03, (-0.16, PAD_Y + 1.10, WALL_R + 0.015), "steel:" + STEEL_D, (90, 0, 0), seg=8, bevel=0, keep=False)
    k.tube([(0.30, PAD_Y + 0.12, cz - 0.16), (0.44, PAD_Y + 0.018, cz - 0.20), (0.95, PAD_Y + 0.018, cz - 0.22), (1.25, PAD_Y + 0.018, cz - 0.02)], 0.018, "rubber:" + RUBBER, seg=6, bend=0.1, keep=False)
    k.pop()


def _ladder(k: Kit) -> None:
    """A service ladder to the gutter and the dome's track, at yaw 55."""
    if k.far:
        return
    k.push((0, 0, 0), (0, 55, 0))
    z = WALL_R + 0.30
    rail = "worn:" + TEAL
    for sx in (-1, 1):
        k.tube([(sx * 0.19, PAD_Y, z + 0.05), (sx * 0.19, 1.55, z), (sx * 0.19, 1.66, z - 0.10), (sx * 0.19, 1.50, z - 0.22)], 0.019, rail, seg=5, bend=0.05 if k.near else 0.0, keep=True)
        k.cyl(0.04, 0.02, (sx * 0.19, PAD_Y + 0.01, z + 0.05), "steel:" + STEEL_D, seg=6, bevel=0, keep=False)
        for y in (0.55, 1.22):  # stand-offs to the wall
            k.box((0.025, 0.025, 0.30), (sx * 0.19, y, z - 0.13), "steel:" + STEEL_D, bevel=0, keep=False)
    n = 6 if k.near else 3
    for i in range(n):
        y = 0.40 + i * (1.12 / (n - 1))
        zz = z + 0.05 - 0.05 * (y - PAD_Y) / (1.55 - PAD_Y)
        k.cyl(0.013, 0.38, (0, y, zz), "steel:" + STEEL, (0, 0, 90), seg=5, bevel=0, keep=True)
    k.pop()


def _mast(k: Kit) -> None:
    """A slim mast on the pad behind the drum (clear of the dome's halves when they open), with an
    amber marker lamp and one stay to the track."""
    x, z = -0.90, -1.84
    k.tube([(x, PAD_Y, z), (x, 2.76, z)], 0.024, "steel:" + STEEL_M, seg=6, keep=True)
    if not k.far:
        k.cyl(0.09, 0.03, (x, PAD_Y + 0.015, z), "steel:" + STEEL_D, seg=8, bevel=0, keep=1)
        k.tube([(x, 1.50, z), (x * 0.86, CORNICE_TOP - 0.03, z * 0.86)], 0.014, "steel:" + STEEL_D, seg=4, keep=1)
        k.cyl(0.045, 0.04, (x, 2.77, z), "steel:" + STEEL_D, seg=8, bevel=0, keep=1)
    k.lathe([(0.04, 2.79), (0.046, 2.83), (0.036, 2.875), (0.0, 2.89)], (x, 0, z), "lamp:" + AMBER, seg=8, keep=True, caps=False, size=0.5)
    if k.near:
        k.lathe([(0.06, 2.895), (0.0, 2.91)], (x, 0, z), "steel:" + STEEL_D, seg=8, keep=True, caps=False)


def _yard(k: Kit) -> None:
    """Someone works here: a crate and a case by the wall at yaw 130."""
    if k.far:
        return
    k.push((0, 0, 0), (0, 126, 0))
    k.box((0.48, 0.36, 0.46), (0.42, PAD_Y + 0.18, 1.98), "wood:" + WOODC, (0, 6, 0), bevel=0.012, keep=True)
    if k.near:
        for sx in (-1, 1):
            k.box((0.05, 0.38, 0.02), (0.42 + sx * 0.19, PAD_Y + 0.18, 2.215), "wood:" + shade(WOODC, 0.8), (0, 6, 0), bevel=0, keep=True)
    k.box((0.38, 0.22, 0.30), (0.44, PAD_Y + 0.47, 1.97), "worn:" + CREAM_D, (0, -12, 0), bevel=0.02, keep=1)
    k.box((0.39, 0.03, 0.31), (0.44, PAD_Y + 0.515, 1.97), "steel:" + STEEL_D, (0, -12, 0), bevel=0, keep=False)
    k.pop()


def _pier(k: Kit) -> None:
    """The fixed pier inside: a bolted base and the outer sleeve the lift column runs in."""
    if k.far:
        return
    k.lathe([(0.42, PAD_Y), (0.42, PAD_Y + 0.05), (0.30, PAD_Y + 0.07), (0.27, PAD_Y + 0.30), (0.27, PIER_TOP - 0.07), (0.30, PIER_TOP - 0.06), (0.30, PIER_TOP), (0.19, PIER_TOP)],
        (0, 0, 0), "worn:" + GRAPHITE, seg=14, keep=True, caps=False)
    if k.near:
        for i in range(6):
            a = math.radians(i * 60)
            _stud(k, (math.cos(a) * 0.36, PAD_Y + 0.055, math.sin(a) * 0.36), (0, 1, 0), r=0.022)


# --- the dome ---------------------------------------------------------------------------------------

def _dome_profile(rings: int, scale: float = 1.0, lap: float = 0.0, tiers: int = 3) -> list:
    """(radius, height) from the rim to the crown. `lap`: each tier's lower edge stands this proud."""
    h = DOME_R - SKIRT
    out = [(DOME_R * scale + lap, 0.0)]
    per = max(1, rings // tiers)
    for t in range(tiers):
        for j in range(per + 1):
            if t and j == 0:
                continue
            f = j / per
            a = math.radians(90.0 * (t + f) / tiers)
            r = DOME_R * scale * math.cos(a)
            y = SKIRT + h * scale * math.sin(a)
            if lap and j == per and t < tiers - 1:
                out.append((r, y))
                out.append((r + lap * math.cos(a), y + lap * math.sin(a) * 0.3))  # the next tier laps over
            else:
                off = lap * (1.0 - f)
                out.append((r + off * math.cos(a), y + off * math.sin(a)))
    return out


def _shell(k: Kit) -> None:
    """The dome half on the -X side, drawn round its hinge at (-DOME_R, 0, 0) of the dome."""
    k.part("Shell")
    k.push((DOME_R, 0, 0))
    edge = "worn:" + shade(TEAL_D, 0.9)
    if k.near:
        prof = _dome_profile(12, lap=0.018)
        looks = ["worn:" + DOMEC, "paint:" + shade(DOMEC, 0.95), "chipped:" + DOMEC, "worn:" + shade(DOMEC, 0.97), "worn:" + mix(DOMEC, RUST, 0.16), "worn:" + DOMEC]
        for i in range(6):
            _arc(k, 180.0 + i * 30.0, 210.0 + i * 30.0, prof, looks[i], 3, caps=False, crease=25.0)
        # standing seams between the gores
        seam = _dome_profile(6, scale=1.004)
        for i in range(1, 6):
            yaw = 180.0 + i * 30.0
            k.tube([pol(yaw, r, y) for r, y in seam[:-1]] + [pol(yaw, 0.10, seam[-1][1] - 0.004)], 0.016, "worn:" + CREAM_D, seg=4, bend=0, keep=True)
    else:
        prof = _dome_profile(6 if k.low else 3, tiers=3 if k.low else 1)
        if k.far:
            prof = [(DOME_R, 0.0), (DOME_R, SKIRT), (DOME_R * 0.80, SKIRT + (DOME_R - SKIRT) * 0.62), (DOME_R * 0.42, SKIRT + (DOME_R - SKIRT) * 0.92), (0.0, DOME_R)]
        _arc(k, 180.0, 360.0, prof, "worn:" + DOMEC, 20 if k.low else 18, caps=False, crease=25.0)
    # the dark inside
    if not k.far:
        inner = list(reversed(_dome_profile(6 if k.near else 3, scale=0.972)))
        _arc(k, 180.0, 360.0, inner, "steel:" + IRONC, 12 if k.near else 10, caps=False, ao=0.65)
    # the rim angle the half stands on, and the flange along the slit edge
    _arc(k, 180.0, 360.0, [(DOME_R - 0.06, 0.0), (DOME_R + 0.035, 0.0), (DOME_R + 0.035, 0.05), (DOME_R + 0.004, 0.065)] if not k.far else [(DOME_R + 0.03, 0.0), (DOME_R + 0.03, 0.06)],
        edge, 18 if k.near else 20, caps=False) if not k.low else _arc(k, 180.0, 360.0, [(DOME_R + 0.035, 0.0), (DOME_R + 0.035, 0.05), (DOME_R + 0.004, 0.065)], edge, 20, caps=False)
    # the slit edge: a strap over the skin along it, and the edge plate closing the double skin
    strap = _dome_profile(12 if k.near else 3, scale=1.014)
    if not k.far:
        for yaw0 in (180.0, 357.0):
            _arc(k, yaw0, yaw0 + 3.0, strap, edge, 1, caps=False, crease=25.0)
    outer = _dome_profile(10 if k.near else 3, scale=1.012)
    inner_e = _dome_profile(10 if k.near else 3, scale=0.965)
    poly = [(r, y) for r, y in outer[:-1]] + [(-r, y) for r, y in reversed(outer)] + [(-r, y) for r, y in inner_e[:-1]] + [(r, y) for r, y in reversed(inner_e)]
    k.prism(poly, 0.03, (-0.016, 0, 0), edge, (0, 90, 0), keep=True, crease=60.0)
    # half the crown cap
    if not k.far:
        _arc(k, 180.0, 360.0, [(0.21, DOME_R - 0.012), (0.20, DOME_R + 0.012), (0.0, DOME_R + 0.024)], edge, 6, caps=False)
    k.pop()
    if k.far:
        return
    # the hinge: a long knuckle on the rim, two straps up the skirt, a roller either end on the rails
    k.cyl(0.05, 0.56, (0, 0.0, 0), "steel:" + STEEL_D, (90, 0, 0), seg=8, bevel=0.01, keep=1)
    for sz in (-1, 1):
        k.box((0.03, 0.26, 0.09), (-0.03, 0.12, sz * 0.19), edge, bevel=0.006, keep=1)
        k.cyl(0.07, 0.05, (0, 0.0, sz * 0.31), "steel:" + STEEL_M, (90, 0, 0), seg=8, bevel=0, keep=False)
        if k.near:
            for y in (0.07, 0.20):
                _stud(k, (-0.046, y, sz * 0.19), (-1, 0, 0), r=0.012)

def _dome_ring(k: Kit) -> None:
    """The ring that turns on the track (round the dome's centre) and the two hinge rails."""
    k.part("DomeRing")
    dark = "worn:" + NAVY
    k.lathe([(DOME_R + 0.075, -0.06), (DOME_R + 0.075, -0.012), (DOME_R + 0.05, 0.0), (DOME_R - 0.10, 0.0), (DOME_R - 0.10, -0.06)], (0, 0, 0), dark, seg=32, keep=True, caps=False)
    if k.far:
        return
    for sx in (-1, 1):
        # the rail bracket the hinge slides out on (0.32 m), with an end stop
        k.box((0.50, 0.05, 0.72), (sx * (DOME_R + 0.20), -0.085, 0), dark, bevel=0, keep=True)
        for sz in (-1, 1):
            k.box((0.50, 0.03, 0.035), (sx * (DOME_R + 0.21), -0.055, sz * 0.31), "steel:" + STEEL, bevel=0, keep=1)
            k.box((0.03, 0.10, 0.09), (sx * (DOME_R + 0.455), -0.03, sz * 0.31), "paint:" + OCHRE, bevel=0, keep=False)
            k.box((0.30, 0.04, 0.04), (sx * (DOME_R + 0.16), -0.125, sz * 0.25), "steel:" + STEEL_D, (0, 0, sx * 14), bevel=0, keep=False)  # gusset to the ring
        # the drive that swings the half: a screw jack between the rails
        k.cyl(0.03, 0.44, (sx * (DOME_R + 0.21), -0.04, 0.42), "steel:" + STEEL, (0, 0, 90), seg=6, bevel=0, keep=False)
        k.box((0.12, 0.10, 0.12), (sx * (DOME_R + 0.40), -0.03, 0.42), "worn:" + TEAL, bevel=0, keep=False)
    if k.near:
        for i in range(16):  # the wheels' bolts round the ring
            yaw = 11.25 + i * 22.5
            if abs(abs(((yaw + 180) % 360) - 180) - 90) > 16:
                _stud(k, pol(yaw, DOME_R + 0.078, -0.035), pol(yaw, 1.0), r=0.014)


# --- the instrument ---------------------------------------------------------------------------------

def _lift(k: Kit) -> None:
    """The fork and the rising column, round the tube's pivot (y 0 here is the pivot)."""
    k.part("Lift")
    if k.far:
        k.box((0.86, 0.90, 0.20), (0, -0.50, 0), "worn:" + TEAL, bevel=0, keep=True, faces="xXzZ")
        return
    arm = "worn:" + TEAL
    for sx in (-1, 1):
        k.prism([(-0.10, -0.92), (0.10, -0.92), (0.085, -0.02), (0.05, 0.075), (-0.05, 0.075), (-0.085, -0.02)], 0.07, (sx * 0.375, 0, 0), arm, (0, 90, 0), keep=True)
        k.cyl(0.085, 0.03, (sx * 0.42, 0, 0), "steel:" + STEEL_D, (0, 0, 90), seg=8, bevel=0, keep=1)
        if k.near:
            k.cyl(0.03, 0.02, (sx * 0.44, 0, 0), "steel:" + STEEL, (0, 0, 90), seg=6, bevel=0, keep=True)
            k.box((0.012, 0.52, 0.09), (sx * 0.414, -0.52, 0), "worn:" + shade(TEAL, 0.8), bevel=0, keep=True)  # a pressed rib
            for y in (-0.80, -0.24):
                for z in (-0.05, 0.05):
                    _stud(k, (sx * 0.412, y, z), (sx, 0, 0), r=0.011)
    k.box((0.86, 0.11, 0.26), (0, -0.90, 0), arm, bevel=0.02, keep=True)
    k.cyl(0.25, 0.05, (0, -0.975, 0), "steel:" + STEEL_D, seg=12, bevel=0, keep=1)
    # the column that rises out of the pier (0.35 m of it shows when the dome is open)
    k.cyl(0.17, 0.56, (0, -1.27, 0), "steel:" + STEEL, seg=10, bevel=0, keep=True)
    # the hand controller hung on the fork, its lead down to the turntable
    if k.near:
        k.box((0.02, 0.14, 0.08), (0.42, -0.42, 0.0), "rubber:" + IRONC, bevel=0.006, keep=True)
        k.lamp((0.008, 0.02, 0.02), (0.432, -0.385, 0.0), "pilot:" + AMBER)
        k.tube([(0.42, -0.49, 0.0), (0.43, -0.74, 0.03), (0.36, -0.94, 0.10), (0.20, -0.955, 0.16)], 0.008, "rubber:" + RUBBER, seg=4, bend=0.04, keep=True)


def _tube(k: Kit) -> None:
    """The refractor round its pivot: axis along Z, the objective at -Z (the game tilts it up)."""
    k.part("Tube")
    tube = "worn:" + CREAM
    dark = "worn:" + GRAPHITE
    rz = (90, 0, 0)  # a lathe's height becomes Z
    if k.far:
        k.lathe([(0.26, -1.14), (0.26, 0.70)], (0, 0, 0), tube, rz, seg=10, keep=True)
        return
    # dew shield with the objective set back in it
    k.lathe([(0.0, -1.05), (0.245, -1.05)], (0, 0, 0), GLASS, rz, seg=14 if k.near else 12, keep=True, caps=False)
    k.lathe([(0.245, -1.05), (0.262, -1.14), (0.285, -1.14), (0.285, -0.88), (0.25, -0.87)], (0, 0, 0), dark, rz, seg=14 if k.near else 12, keep=True, caps=False)
    # the tube, the rear cell and the focuser
    k.lathe([(0.25, -0.88), (0.25, -0.80), (0.25, 0.52), (0.25, 0.60)] if not k.low else [(0.25, -0.88), (0.25, 0.60)], (0, 0, 0), tube, rz, seg=14 if k.near else 12, keep=True, caps=False)
    k.lathe([(0.25, 0.60), (0.268, 0.61), (0.268, 0.69), (0.20, 0.72), (0.0, 0.72)], (0, 0, 0), dark, rz, seg=14 if k.near else 12, keep=True, caps=False)
    _air(k, 4)
    k.cyl(0.07, 0.14, (0, 0, 0.78), "steel:" + BRASS, rz, seg=8, bevel=0, keep=1)
    k.box((0.11, 0.11, 0.11), (0, 0.012, 0.89), dark, bevel=0, keep=1)
    k.cyl(0.032, 0.13, (0, 0.12, 0.89), "steel:" + BRASS, seg=6, bevel=0, keep=1)
    k.cyl(0.042, 0.035, (0, 0.20, 0.89), "rubber:" + RUBBER, seg=6, bevel=0, keep=False)
    if k.near:
        for sx in (-1, 1):  # focus knobs
            k.cyl(0.03, 0.03, (sx * 0.10, 0, 0.78), "steel:" + STEEL_D, (0, 0, 90), seg=6, bevel=0, keep=True)
    # two cradle rings and the trunnions they carry
    for z in (-0.20, 0.20):
        k.lathe([(0.25, z - 0.035), (0.272, z - 0.03), (0.272, z + 0.03), (0.25, z + 0.035)], (0, 0, 0), "worn:" + TEAL, rz, seg=14 if k.near else 12, keep=True, caps=False)
        _air(k)
    for sx in (-1, 1):
        k.box((0.06, 0.16, 0.48), (sx * 0.285, 0, 0), "worn:" + TEAL, bevel=0, keep=1)
        k.cyl(0.06, 0.05, (sx * 0.312, 0, 0), "steel:" + STEEL, (0, 0, 90), seg=8, bevel=0, keep=1)
    # finder scope on two stalks
    k.push((0.15, 0.335, -0.30))
    k.cyl(0.04, 0.46, (0, 0, 0), dark, rz, seg=6, bevel=0, keep=1)
    k.cyl(0.05, 0.08, (0, 0, -0.25), "steel:" + BRASS, rz, seg=6, bevel=0, keep=False)
    k.cyl(0.026, 0.07, (0, 0, 0.26), "steel:" + BRASS, rz, seg=6, bevel=0, keep=False)
    for z in (-0.13, 0.13):
        k.box((0.03, 0.09, 0.03), (-0.03, -0.055, z), "steel:" + STEEL_D, (0, 0, -24), bevel=0, keep=False)
    k.pop()
    # balance weight: a bar under the rear half with a sliding cast weight
    k.cyl(0.016, 0.62, (0, -0.325, 0.33), "steel:" + STEEL, rz, seg=6, bevel=0, keep=1)
    for z in (0.04, 0.62):
        k.box((0.05, 0.09, 0.04), (0, -0.29, z), "steel:" + STEEL_D, bevel=0, keep=False)
    k.cyl(0.085, 0.15, (0, -0.325, 0.43), "worn:" + IRON, rz, seg=8, bevel=0.012, keep=1)
    if k.near:
        k.cyl(0.02, 0.05, (0.095, -0.325, 0.43), "steel:" + BRASS, (0, 0, 90), seg=6, bevel=0, keep=True)  # its clamp screw
        k.handle(0.16, (0, 0.268, 0.44), rot=(-90, 0, 0), r=0.01)  # the grab bar for slewing by hand


def build(k: Kit) -> None:
    k.part("Body")
    _pad(k)
    _wall(k)
    _cornice(k)
    _door(k)
    _annex(k)
    _ladder(k)
    _mast(k)
    _yard(k)
    _pier(k)
    _dome_ring(k)
    _shell(k)
    _lift(k)
    _tube(k)
    # The kit's contact shading takes every piece for a solid box. A ring or a dome shell is mostly
    # air: as a box it would darken everything inside and beside it (the whole wall, the whole dome).
    for part in k.parts.values():
        for c in part.chunks:
            if c.obb is not None and (max(c.obb[2]) > 1.0):
                c.obb = None
