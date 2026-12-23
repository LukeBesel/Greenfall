"""The Bot Fabricator (systems/camp/fabricator_model.gd): an open assembly cell on a slab.

Front (the out-conveyor) +Z, origin on the ground. Same layout as the code-built model it replaces
(YardArt.fabricator_shell, fabricator_bay, arm_part): slab 4.6 x 3.4 m centred at z -0.3, the bay
floor's top at y 0.26, side walls at x +-1.45 (0.3 thick, to y 2.72), the back wall at z -1.6, two
gantry rails at y 2.86 (z -1.3 and 0.6) with the hoist over the pad, the pad (r 0.7) at
(-0.3, 0.32, -0.4), the out-conveyor from z 0.8 to 3.0 (top y 0.5), the console outside the right
wall at (1.95, .., 0.5), the parts rack outside the left wall, the overseer's column at
(0.74, .., -0.38) with its head turning round (0.64, 2.13, -0.29).

Parts (each on its own node in the game):
  `Shell`    everything that stands still; lit as soon as it stands
  `Bay`      the pad, its ring of lamps and the two strip lamps at the mouth: lit while building
  `Head`     the overseer's sensor head, origin at the point it pans and tilts round, looking +Z
  `ArmBase`  an arm's turret, origin on the floor, the shoulder's axis along Z at y 0.42
  `Upper`    the upper arm, origin at the shoulder, 0.9 m along +Y to the elbow (axis Z)
  `Fore`     the fore arm, origin at the elbow, 0.94 m along +Y to the gripper's tip
  `Chassis`, `Housing`, `Visor`   the workpiece in three stages, origin on the pad's top; the
             chassis' deck is at y 0.345 and the housing's top at y 0.66 (where the grippers work)
"""
import math

from kit import *  # noqa: F401,F403
from kit import _rot_to as kit_rot

NAME = "fabricator"

FLOOR = 0.26
PAD = (-0.3, 0.32, -0.4)
HEAD = (0.64, 2.13, -0.29)
COL = (0.74, -0.38)   # the overseer's cabinet
UPPER = 0.9
FORE = 0.94
SHOULDER = 0.42

SHELL = "paint:" + shade(CREAM, 0.97)
SHELL_D = "worn:" + CREAM_D
FRAME = "paint:" + TEAL
FRAME_D = "paint:" + TEAL_D
LINER = "paint:" + shade(NAVY, 0.8)
DARK = "steel:" + GRAPHITE
CAST = "worn:" + STEEL_M
ARM = "paint:" + ORANGE
ARM_W = "chipped:" + ORANGE
GLASS = "paint:10161c"


def _stud(k: Kit, pos, normal, r=0.014, mat="steel:" + STEEL_M) -> None:
    """A plain bolt head (near only): five sides and a top, 15 triangles."""
    if k.near:
        k.lathe([(r, 0.0), (r, r * 0.8), (0.0, r * 0.8)], pos, mat, kit_rot(normal), seg=5, keep=True, caps=False, crease=20.0)


def _ring(k: Kit, centre, radius, n, axis="y", r=0.014, phase=0.0) -> None:
    """Bolt heads on a circle round `centre`, standing along the axis ("y", "z" or "-z")."""
    for i in range(n):
        a = phase + 2 * math.pi * i / n
        c, s = math.cos(a) * radius, math.sin(a) * radius
        if axis == "y":
            _stud(k, (centre[0] + c, centre[1], centre[2] + s), (0, 1, 0), r)
        else:
            _stud(k, (centre[0] + c, centre[1] + s, centre[2]), (0, 0, 1 if axis == "z" else -1), r)


def _louvre(k: Kit, w, h, pos, mat, rot=(0, 0, 0), slats=4) -> None:
    """kit.vent at a fifth of its triangles: a dark recess, tilted slats, a flat frame. Faces local +Z."""
    k.push(pos, rot)
    k.box((w, h, 0.01), (0, 0, 0.002), "steel:" + shade(IRON, 0.7), bevel=0, keep=1 if max(w, h) >= k.min_size else None, faces="Z")
    if not k.far:
        n = slats if k.near else max(2, slats // 2)
        for i in range(n):
            y = -h / 2 + h * (i + 0.5) / n
            k.box((w * 0.96, h / n * 0.62, 0.008), (0, y, 0.016), mat, (-32, 0, 0), bevel=0, keep=True, faces="ZY")
    if k.near:
        for sx in (-1, 1):
            k.box((0.016, h + 0.03, 0.026), (sx * (w / 2 + 0.006), 0, 0.012), mat, bevel=0, keep=True, faces="ZxX")
        for sy in (-1, 1):
            k.box((w + 0.03, 0.016, 0.026), (0, sy * (h / 2 + 0.006), 0.012), mat, bevel=0, keep=True, faces="ZyY")
    k.pop()


def _bar_handle(k: Kit, length, pos, rot=(0, 0, 0), stand=0.03) -> None:
    """A flat bar handle along local Y, standing off local +Z (near only)."""
    if not k.near:
        return
    k.push(pos, rot)
    k.box((0.016, length, 0.012), (0, 0, stand), "steel:" + STEEL, bevel=0, keep=True)
    for sy in (-1, 1):
        k.box((0.014, 0.014, stand), (0, sy * (length / 2 - 0.012), stand / 2), "steel:" + STEEL_M, bevel=0, keep=True, faces="xXyY")
    k.pop()


def _link(r0: float, r1: float, length: float, n: int) -> list:
    """A cast link's outline: two round ends (radius r0 at the origin, r1 at +Y length) and the flanks."""
    pts = []
    for i in range(n + 1):
        a = math.pi + math.pi * i / n
        pts.append((r0 * math.cos(a), r0 * math.sin(a)))
    for i in range(n + 1):
        a = math.pi * i / n
        pts.append((r1 * math.cos(a), length + r1 * math.sin(a)))
    return pts


# --- The shell --------------------------------------------------------------------------------------

def _slab(k: Kit) -> None:
    k.box((4.6, 0.22, 3.4), (0, 0.11, -0.3), "concrete:b4afa5", bevel=0.03, keep=True)
    k.box((2.6, 0.04, 2.36), (0, FLOOR - 0.02, -0.4), "tread:" + STEEL_D, bevel=0, keep=True, faces="xXzZY")
    if k.far:
        return
    # A steel kerb along the front edge and the threshold plate the bot rolls over.
    k.box((4.64, 0.07, 0.05), (0, 0.19, 1.405), "steel:" + STEEL_D, bevel=0, keep=1, faces="xXZY")
    k.box((1.5, 0.025, 0.5), (0, 0.2325, 1.03), "plate:" + STEEL_M, bevel=0, keep=1, faces="xXZY")
    for sx in (-1, 1):
        k.hazard((0.5, 0.11), (sx * 1.0, 0.246, 0.86), (-90, 0, 0))
    # Anchor plates at the slab's corners.
    for sx in (-1, 1):
        for z in (-1.88, 1.28):
            k.box((0.16, 0.02, 0.16), (sx * 2.18, 0.23, z), "steel:" + STEEL_D, bevel=0, keep=False, faces="xXzZY")
            _stud(k, (sx * 2.18, 0.24, z), (0, 1, 0), 0.024)


def _wall(k: Kit, s: int) -> None:
    """A side wall: two posts, an outer skin of two pressed panels, a dark liner."""
    x = s * 1.45
    # The mouth's post: cream, chamfered, on a graphite shoe.
    if k.near:
        k.box((0.30, 2.50, 0.20), (x, 1.47, 0.70), "paint:" + CREAM, bevel=0.03, keep=True)
    else:  # clear of the shoe and the cap, or their contact shadow spreads over the whole plain face
        k.box((0.30, 2.22, 0.20), (x, 1.57, 0.70), "paint:" + CREAM, bevel=0, keep=True, faces="xXzZ")
        k.box((0.34, 0.26, 0.24), (x, 0.33, 0.70), DARK, bevel=0, keep=True, faces="xXzZY")
    k.box((0.30, 2.50, 0.16), (x, 1.47, -1.60), FRAME_D, bevel=0, keep=True, faces="xXzZ")
    k.box((0.07, 2.46, 2.12), (s * 1.565, 1.47, -0.45), SHELL, bevel=0, keep=True, faces="xX")
    k.box((0.05, 2.46, 2.12), (s * 1.325, 1.47, -0.45), LINER, bevel=0, keep=True, faces="xX")
    k.box((0.36, 0.10, 2.56), (x, 2.75, -0.40), FRAME, bevel=0.025, keep=True)
    if k.far:
        return
    if k.near:
        k.box((0.34, 0.20, 0.24), (x, 0.34, 0.70), DARK, bevel=0, keep=True, faces="xXzZY")
    k.hazard((0.30, 0.20), (x, 0.56, 0.801))
    k.box((0.31, 0.06, 0.21), (x, 2.60, 0.70), "paint:" + ORANGE, bevel=0, keep=1, faces="xXzZ")
    # Outside: a kick rail, a mid rib, two pressed panels, a louvre low down.
    yaw = s * 90
    k.box((0.04, 0.12, 2.12), (s * 1.615, 0.36, -0.45), "steel:" + STEEL_D, bevel=0, keep=1, faces="xXY")
    k.box((0.05, 2.20, 0.09), (s * 1.62, 1.50, -0.45), FRAME, bevel=0, keep=1, faces="xXzZ")
    for z in (-0.985, 0.085):
        k.box((0.90, 1.50, 0.016), (s * 1.607, 1.60, z), "panel:" + CREAM, (0, yaw, 0), bevel=0, fit=True, keep=1, faces="ZxXyY")
        _louvre(k, 0.56, 0.22, (s * 1.602, 0.62, z), "paint:" + CREAM_D, (0, yaw, 0), slats=3)
    k.quad((0.40, 0.055), (s * 1.6165, 2.20, 0.085), "paint:ffffff@marks", (0, yaw, 0), keep=False)
    # Inside: three ribs and a cable tray along the top.
    for z in (-1.0, -0.45, 0.10):
        k.box((0.04, 2.30, 0.06), (s * 1.285, 1.42, z), "steel:" + STEEL_D, bevel=0, keep=1 if z != -0.45 else False, faces="xXzZ")
    k.box((0.07, 0.05, 2.0), (s * 1.27, 2.42, -0.45), "steel:" + STEEL_M, bevel=0, keep=False, faces="xXyY")


def _left_inside(k: Kit) -> None:
    """The left wall's inner face (the side the play camera sees): tool board, shelf, hose."""
    x = -1.295
    k.box((1.0, 0.72, 0.02), (x + 0.012, 1.62, -0.44), "perf:" + STEEL_M, (0, 90, 0), bevel=0, keep=1, faces="ZxXyY")
    for y in (2.0, 1.245):
        k.box((1.06, 0.035, 0.03), (x + 0.015, y, -0.44), FRAME_D, (0, 90, 0), bevel=0, keep=False, faces="ZyY")
    if k.near:
        # Spanners in three sizes, a driver, a coil of welding lead.
        for i, ln in enumerate((0.34, 0.28, 0.22)):
            z = -0.80 + i * 0.13
            k.box((0.022, ln, 0.01), (x + 0.03, 1.72 - (0.34 - ln) / 2, z), "steel:" + STEEL, (0, 90, 0), bevel=0, keep=True, faces="ZxXyY")
            k.box((0.05, 0.05, 0.012), (x + 0.03, 1.72 + 0.17, z), "steel:" + STEEL, (0, 90, 45), bevel=0, keep=True, faces="ZxXyY")
        k.box((0.03, 0.20, 0.03), (x + 0.035, 1.50, -0.34), "rubber:" + shade(ORANGE, 0.8), bevel=0, keep=True)
        k.box((0.012, 0.16, 0.012), (x + 0.035, 1.68, -0.34), "steel:" + STEEL, bevel=0, keep=True, faces="xXzZ")
        k.lathe([(0.09, -0.025), (0.135, -0.025), (0.135, 0.025), (0.09, 0.025)], (x + 0.045, 1.62, -0.08), "rubber:" + RUBBER, (0, 0, 90), seg=8, keep=True, caps=False)
    # A shelf on brackets with two small bins and a tin.
    k.box((0.22, 0.025, 0.9), (x + 0.11, 1.0, -0.5), "steel:" + STEEL_M, bevel=0, keep=1)
    for z in (-0.88, -0.12):
        k.prism([(0, 0), (0.2, 0.14), (0, 0.14)], 0.02, (x, 0.85, z), "steel:" + STEEL_D, keep=False)
    k.box((0.17, 0.12, 0.24), (x + 0.11, 1.073, -0.74), "chipped:" + TEAL_D, bevel=0, keep=False)
    k.box((0.17, 0.10, 0.20), (x + 0.11, 1.063, -0.42), "worn:" + CREAM_D, bevel=0, keep=False)
    k.cyl(0.05, 0.14, (x + 0.11, 1.083, -0.2), "rusty:" + GREEN_L, bevel=0, seg=6, keep=False)


def _back(k: Kit) -> None:
    k.box((2.94, 2.36, 0.10), (0, 1.42, -1.56), LINER, bevel=0, keep=True, faces="Z")
    k.box((2.94, 2.36, 0.06), (0, 1.42, -1.665), SHELL, bevel=0, keep=True, faces="z")
    k.box((3.2, 0.10, 0.22), (0, 2.65, -1.60), FRAME, bevel=0, keep=True)
    if k.far:
        return
    for x in (-0.8, 0.0, 0.8):
        k.box((0.08, 2.28, 0.06), (x, 1.42, -1.48), FRAME, bevel=0, keep=1, faces="xXZ")
    # Inside: a long louvre, a strip light under a hood, the service marks, a wall box.
    _louvre(k, 0.60, 0.40, (-0.40, 0.80, -1.507), "paint:" + TEAL_D, slats=5)
    k.box((2.30, 0.05, 0.12), (0, 2.50, -1.455), DARK, bevel=0, keep=1)
    k.lamp((2.20, 0.03, 0.07), (0, 2.465, -1.455), "lamp:" + LAMP, keep=1)
    k.quad((0.52, 0.07), (-0.40, 1.95, -1.509), "paint:ffffff@marks", keep=False)
    k.quad((0.30, 0.30), (-0.40, 1.52, -1.509), "paint:ffffff@tools", keep=1)
    k.box((0.30, 0.38, 0.10), (0.40, 1.75, -1.46), SHELL_D, bevel=0, keep=1, faces="xXyYZ")
    k.quad((0.18, 0.04), (0.40, 1.84, -1.408), "paint:fff3d8@label", keep=False)
    k.lamp((0.04, 0.04, 0.012), (0.33, 1.66, -1.406), "pilot:" + AMBER, keep=False)
    k.tube([(0.40, 1.56, -1.46), (0.40, 0.42, -1.46)], 0.018, "steel:" + STEEL_M, seg=4, keep=False)
    # Outside: three pressed panels, a kick rail, a switch cabinet, the air line with its drops.
    for x in (-0.96, 0.0, 0.96):
        k.box((0.86, 1.70, 0.016), (x, 1.50, -1.70), "panel:" + CREAM_D, (0, 180, 0), bevel=0, fit=True, keep=1, faces="ZxXyY")
    k.box((2.94, 0.12, 0.04), (0, 0.36, -1.71), "steel:" + STEEL_D, bevel=0, keep=1, faces="zxXY")
    k.box((0.50, 0.80, 0.20), (0.70, 0.95, -1.80), SHELL_D, bevel=0.025, keep=1)
    k.box((0.42, 0.70, 0.012), (0.70, 0.95, -1.904), "panel:" + CREAM, (0, 180, 0), bevel=0, fit=True, keep=1, faces="ZxXyY")
    _bar_handle(k, 0.16, (0.86, 0.95, -1.91), (0, 180, 0))
    if k.near:
        k.tube([(-1.30, 0.25, -1.80), (-1.30, 2.40, -1.80), (1.30, 2.40, -1.80), (1.30, 2.40, -1.66)], 0.06, "worn:" + STEEL, seg=6, bend=0.12, keep=True)
    else:
        k.tube([(-1.30, 0.25, -1.80), (-1.30, 2.46, -1.80)], 0.06, "worn:" + STEEL, seg=4, keep=True)
        k.tube([(-1.36, 2.40, -1.80), (1.30, 2.40, -1.80)], 0.06, "worn:" + STEEL, seg=4, keep=True)
    k.cyl(0.078, 0.05, (-1.30, 1.3, -1.80), CAST, bevel=0, seg=6, keep=False)
    k.cyl(0.078, 0.05, (0.0, 2.40, -1.80), CAST, (0, 0, 90), bevel=0, seg=6, keep=False)
    for x in (-0.6, 0.6):
        k.box((0.05, 0.05, 0.10), (x, 2.40, -1.73), "steel:" + STEEL_D, bevel=0, keep=False, faces="xXyY")
    k.cyl(0.11, 0.05, (-1.30, 0.245, -1.80), CAST, bevel=0, seg=6, keep=False)


def _gantry(k: Kit) -> None:
    """Two I-beam rails across the walls, a bridge with a chain hoist over the pad."""
    for z in (-1.3, 0.6):
        if k.far:
            k.box((3.2, 0.16, 0.14), (0, 2.88, z), FRAME_D, bevel=0, keep=True)
            continue
        k.box((3.2, 0.13, 0.04), (0, 2.88, z), FRAME_D, bevel=0, keep=True, faces="zZ")
        for y in (2.81, 2.95):
            k.box((3.2, 0.025, 0.14), (0, y, z), FRAME_D, bevel=0, keep=True, faces="zZyY")
        for sx in (-1, 1):
            k.box((0.03, 0.17, 0.15), (sx * 1.60, 2.88, z), DARK, bevel=0, keep=False)
            k.hazard((0.16, 0.08), (sx * 1.50, 2.88, z + 0.0215), keep=False)
    # The sign's two stubs on the front rail.
    for x in (-0.14, 0.14):
        k.box((0.05, 0.14, 0.05), (x, 3.03, 0.6), DARK, bevel=0, keep=1, faces="xXzZ")
    if k.far:
        k.box((0.24, 0.3, 2.0), (-0.3, 2.9, -0.35), DARK, bevel=0, keep=True)
        return
    bx = -0.30
    k.box((0.20, 0.10, 2.08), (bx, 3.02, -0.35), "worn:" + STEEL_D, bevel=0, keep=True)
    for z in (-1.3, 0.6):  # end trucks with their wheels
        k.box((0.34, 0.09, 0.20), (bx, 3.01, z), DARK, bevel=0, keep=False)
        for dx in (-0.12, 0.12):
            k.cyl(0.04, 0.03, (bx + dx, 2.975, z + 0.09), "steel:" + STEEL, (90, 0, 0), bevel=0, seg=6, keep=False)
    # The hoist: gear case, drum, motor, chain and hook block.
    k.box((0.24, 0.20, 0.26), (bx, 2.855, -0.40), "chipped:" + CREAM_D, bevel=0.03, keep=1)
    k.cyl(0.085, 0.16, (bx, 2.855, -0.61), DARK, (90, 0, 0), bevel=0, seg=8, keep=False)
    k.cyl(0.07, 0.10, (bx, 2.855, -0.22), "steel:" + STEEL_M, (90, 0, 0), bevel=0, seg=6, keep=False)
    k.quad((0.14, 0.035), (bx + 0.1215, 2.87, -0.40), "paint:fff3d8@label", (0, 90, 0), keep=False)
    k.tube([(bx, 2.76, -0.40), (bx, 2.10, -0.40)], 0.012, "steel:" + STEEL_M, seg=4, keep=1)
    k.box((0.09, 0.13, 0.06), (bx, 2.05, -0.40), "paint:" + OCHRE, bevel=0, keep=1)
    k.tube([(bx, 1.99, -0.40), (bx, 1.91, -0.40), (bx + 0.06, 1.90, -0.40), (bx + 0.07, 1.95, -0.40)], 0.013, "steel:" + STEEL_D, seg=4, bend=0.0, keep=False)
    # The pendant on its cable.
    k.tube([(bx + 0.08, 2.76, -0.30), (bx + 0.42, 2.30, -0.26), (bx + 0.42, 1.72, -0.26)], 0.008, "rubber:" + RUBBER, seg=4, bend=0.15, keep=False)
    k.box((0.05, 0.14, 0.04), (bx + 0.42, 1.66, -0.26), "rubber:" + shade(OCHRE, 0.9), bevel=0, keep=False)
    # A strip light under the front rail and the beacon on the right wall's corner.
    k.box((2.30, 0.035, 0.12), (0, 2.78, 0.6), DARK, bevel=0, keep=1, faces="xXzZ")
    k.lamp((2.20, 0.02, 0.08), (0, 2.757, 0.6), "lamp:" + LAMP, keep=1)
    k.cyl(0.085, 0.05, (1.45, 2.825, 0.77), DARK, bevel=0, seg=8, keep=False)
    k.lathe([(0.062, 2.85), (0.062, 2.93), (0.045, 2.965), (0.0, 2.975)], (1.45, 0, 0.77), "pilot:" + AMBER, seg=8, keep=1, caps=False)


def _conveyor(k: Kit) -> None:
    """The out-conveyor: a gravity roller track from the bay's mouth to the front."""
    z0 = 0.9
    if k.far:
        k.box((1.1, 0.18, 2.1), (0, 0.42, z0 + 1.12), "steel:" + STEEL, bevel=0, keep=True)
        return
    for sx in (-1, 1):
        k.box((0.07, 0.17, 2.2), (sx * 0.50, 0.42, z0 + 1.0), FRAME_D, bevel=0, keep=True)
        k.box((0.11, 0.03, 2.2), (sx * 0.50, 0.335, z0 + 1.0), FRAME_D, bevel=0, keep=False, faces="xXyZ")
        k.box((0.07, 0.12, 0.07), (sx * 0.50, 0.28, z0 + 0.2), DARK, bevel=0, keep=1, faces="xXzZ")
        for z in (1.0, 1.85):
            k.box((0.07, 0.33, 0.07), (sx * 0.50, 0.165, z0 + z), DARK, bevel=0, keep=1, faces="xXzZ")
            k.box((0.16, 0.02, 0.14), (sx * 0.50, 0.01, z0 + z), "steel:" + STEEL_D, bevel=0, keep=False, faces="xXzZY")
        k.hazard((0.44, 0.11), (sx * 0.536, 0.425, z0 + 1.92), (0, sx * 90, 0), keep=1)
    for z in (1.0, 1.85):
        k.box((0.94, 0.04, 0.04), (0, 0.12, z0 + z), DARK, bevel=0, keep=1, faces="zZyY")
    n = 10 if k.near else 6
    for i in range(n):
        z = z0 + 0.10 + i * (2.0 / (n - 1))
        k.lathe([(0.048, -0.46), (0.048, 0.46)], (0, 0.452, z), "steel:" + STEEL, (0, 0, 90), seg=7 if k.near else 6, keep=True, caps=False)
    k.box((1.04, 0.10, 0.03), (0, 0.50, z0 + 2.215), "worn:" + STEEL_M, bevel=0, keep=1)  # end stop
    for sx in (-1, 1):
        k.box((0.03, 0.05, 2.1), (sx * 0.475, 0.525, z0 + 1.05), "steel:" + STEEL_M, bevel=0, keep=False, faces="xXY")


def _console(k: Kit) -> None:
    cx, cz = 1.95, 0.5
    if k.far:
        k.box((0.6, 1.2, 0.5), (cx, 0.82, cz), SHELL, bevel=0, keep=True)
        return
    k.box((0.62, 0.08, 0.52), (cx, 0.26, cz), DARK, bevel=0, keep=1, faces="xXzZ")
    k.box((0.60, 0.92, 0.50), (cx, 0.76, cz), SHELL, bevel=0.03, keep=True)
    k.box((0.50, 0.62, 0.014), (cx, 0.68, cz + 0.253), "panel:" + CREAM, bevel=0, fit=True, keep=1, faces="ZxXyY")
    _bar_handle(k, 0.18, (cx + 0.19, 0.70, cz + 0.26))
    _louvre(k, 0.36, 0.16, (cx + 0.302, 0.55, cz), "paint:" + CREAM_D, (0, 90, 0), slats=3)
    # The sloped desk: a hood, the screen, a row of keys.
    k.push((cx, 1.30, cz - 0.08), (-25, 0, 0))
    k.box((0.62, 0.30, 0.52), (0, 0, 0), "paint:" + NAVY, bevel=0.03, keep=True)
    k.box((0.50, 0.25, 0.014), (0, 0.035, 0.262), DARK, bevel=0, keep=1, faces="ZxXyY")
    k.lamp((0.44, 0.19, 0.012), (0, 0.035, 0.270), "lamp:" + WARM, keep=1)
    for i in range(4):
        k.box((0.07, 0.03, 0.012), (-0.18 + i * 0.09, -0.115, 0.266), "rubber:" + (shade(ORANGE, 0.9) if i == 3 else STEEL_D), bevel=0, keep=False, faces="ZxXyY")
    k.pop()
    k.box((0.44, 0.09, 0.014), (cx, 1.06, cz + 0.253), "rubber:" + shade(IRON, 0.8), bevel=0, keep=1, faces="ZxXyY")
    for i, c in enumerate((WARM, AMBER, WARM)):
        k.box((0.045, 0.045, 0.012), (cx - 0.15 + i * 0.12, 1.06, cz + 0.262), "pilot:" + c, bevel=0, keep=1, faces="ZxXyY")
    k.cyl(0.03, 0.03, (cx + 0.16, 1.06, cz + 0.268), "paint:" + shade(ORANGE, 0.85), (90, 0, 0), bevel=0, seg=6, keep=False)
    # Its conduit into the wall and the cable across the floor to the arms.
    k.tube([(cx - 0.20, 0.90, cz - 0.25), (cx - 0.20, 0.90, cz - 0.42), (1.61, 0.90, cz - 0.42)], 0.022, "steel:" + STEEL_M, seg=5, bend=0.05, keep=False)
    k.tube([(1.30, 0.30, 0.20), (1.20, 0.275, -0.05), (1.02, 0.275, -0.42)], 0.02, "rubber:" + RUBBER, seg=4, bend=0.12, keep=False)


def _rack(k: Kit) -> None:
    """Outside the left wall: a steel rack of totes and stock."""
    rx = -1.95
    if k.far:
        k.box((0.36, 0.50, 1.2), (rx - 0.06, 0.56, 0.18), "worn:" + STEEL, bevel=0, keep=True, ao=1.6)
        return
    for z in (-0.46, 0.82):
        for dx in (-0.19, 0.19):
            k.box((0.035, 0.86, 0.035), (rx + dx, 0.65, z), FRAME_D, bevel=0, keep=1, faces="xXzZY")
    for y in (0.27, 0.62):
        k.box((0.42, 0.025, 1.30), (rx, y, 0.18), "steel:" + STEEL_M, bevel=0, keep=1)
    totes = (("chipped:" + CREAM, -0.24), ("worn:" + STEEL_M, 0.18), ("chipped:" + TEAL_D, 0.60))
    for mat, z in totes:
        k.box((0.36, 0.22, 0.38), (rx, 0.395, z), mat, bevel=0, keep=1, faces="xXzZY")
        k.box((0.38, 0.03, 0.40), (rx, 0.50, z), mat, bevel=0, keep=False)
        k.quad((0.14, 0.05), (rx - 0.182, 0.40, z), "paint:fff3d8@label", (0, -90, 0), keep=False)
    k.box((0.36, 0.20, 0.38), (rx, 0.735, 0.60), "worn:" + GREEN_L, bevel=0.02, keep=1)
    # Stock on the upper shelf: bar, a stack of plate, a spare wheel.
    for i in range(3):
        k.cyl(0.022, 0.72, (rx - 0.10 + (i % 2) * 0.05, 0.657 + (i // 2) * 0.04, -0.02), "steel:" + (STEEL if i % 2 else COPPER), (90, 0, 0), bevel=0, seg=5, keep=False)
    k.box((0.20, 0.07, 0.34), (rx + 0.08, 0.668, -0.12), "rust:" + mix(RUST, STEEL, 0.5), bevel=0, keep=1)
    k.cyl(0.10, 0.07, (rx + 0.06, 0.74, 0.20), "rubber:" + RUBBER, (0, 0, 78), bevel=0, seg=8, keep=False)


def _column(k: Kit) -> None:
    """The overseer's stand: a bolted base, its drive cabinet, a mast with the pan bearing on top."""
    px, pz = COL
    hx, hy, hz = HEAD
    if k.far:
        k.box((0.56, 0.95, 0.46), (px, 0.74, pz), SHELL, bevel=0, keep=True)
        k.box((0.12, 0.7, 0.12), (hx, 1.55, hz), DARK, bevel=0, keep=True)
        return
    k.lathe([(0.36, FLOOR), (0.36, FLOOR + 0.05), (0.30, FLOOR + 0.05)], (px, 0, pz), DARK, seg=10, keep=1, caps=False)
    _ring(k, (px, FLOOR + 0.05, pz), 0.325, 6, r=0.02, phase=0.5)
    k.box((0.56, 0.86, 0.46), (px, 0.74, pz), SHELL, bevel=0.03, keep=True)
    k.box((0.60, 0.06, 0.50), (px, 1.19, pz), FRAME, bevel=0, keep=1)
    _louvre(k, 0.32, 0.26, (px, 0.62, pz + 0.232), "paint:" + CREAM_D, slats=4)
    k.box((0.36, 0.20, 0.014), (px, 0.98, pz + 0.234), DARK, bevel=0, keep=1, faces="ZxXyY")
    for i, c in enumerate((AMBER, WARM)):
        k.box((0.04, 0.04, 0.012), (px - 0.12 + i * 0.07, 1.02, pz + 0.243), "pilot:" + c, bevel=0, keep=False, faces="ZxXyY")
    k.quad((0.14, 0.04), (px + 0.07, 1.02, pz + 0.2425), "paint:fff3d8@label", keep=False)
    k.cyl(0.028, 0.025, (px + 0.10, 0.94, pz + 0.25), "steel:" + STEEL, (90, 0, 0), bevel=0, seg=6, keep=False)
    k.box((0.40, 0.62, 0.014), (px - 0.281, 0.72, pz), "panel:" + CREAM, (0, -90, 0), bevel=0, fit=True, keep=1, faces="ZxXyY")
    # The mast: a flanged foot, the tube, the pan bearing the head's neck turns in.
    k.cyl(0.12, 0.04, (hx, 1.24, hz), CAST, bevel=0, seg=8, keep=False)
    k.lathe([(0.062, 1.26), (0.062, 1.76)], (hx, 0, hz), "worn:" + STEEL_D, seg=8, keep=True, caps=False)
    k.lathe([(0.075, 1.74), (0.115, 1.78), (0.115, 1.86), (0.09, 1.885), (0.0, 1.885)], (hx, 0, hz), DARK, seg=10, keep=1, caps=False)
    k.box((0.10, 0.09, 0.12), (hx + 0.14, 1.82, hz), CAST, bevel=0, keep=1)  # the pan motor
    k.tube([(px + 0.16, 1.22, pz - 0.10), (hx + 0.26, 1.62, hz - 0.04), (hx + 0.15, 1.78, hz)], 0.016, "rubber:" + RUBBER, seg=4, bend=0.12, keep=False)


def _shell(k: Kit) -> None:
    k.part("Shell")
    _slab(k)
    for s in (-1, 1):
        _wall(k, s)
    _back(k)
    if not k.far:
        _left_inside(k)
    _gantry(k)
    _conveyor(k)
    _console(k)
    _rack(k)
    _column(k)


# --- The bay ----------------------------------------------------------------------------------------

def _bay(k: Kit) -> None:
    k.part("Bay")
    px, py, pz = PAD
    if k.far:
        k.cyl(0.70, py - FLOOR, (px, (py + FLOOR) / 2, pz), "plate:" + STEEL_D, bevel=0, seg=24, keep=True)
        k.lathe([(0.66, py + 0.006), (0.58, py + 0.006)], (px, 0, pz), "lamp:" + AMBER, seg=24, keep=True, caps=False)
        return
    # The pad: a turned plate, a raised dark annulus the lamps sit in, the worn centre.
    k.lathe([(0.70, FLOOR), (0.70, py - 0.006), (0.685, py + 0.004), (0.55, py + 0.004), (0.54, py)], (px, 0, pz), "steel:" + shade(IRON, 0.9), seg=20, keep=True, caps=False)
    k.lathe([(0.54, py), (0.0, py)], (px, 0, pz), "plate:" + STEEL_M, seg=20, keep=True, caps=False)
    n = 20 if k.near else 10
    for i in range(n):  # a thin ring of lamps round the pad (not a lit disc)
        a = 2 * math.pi * i / n
        k.box((0.12 if k.near else 0.24, 0.016, 0.035), (px + math.cos(a) * 0.62, py + 0.006, pz + math.sin(a) * 0.62), "lamp:" + AMBER, (0, -math.degrees(a) + 90.0, 0), bevel=0, keep=True, faces="zZY" if k.near else "Y")
    if k.near:
        for i in range(4):  # the jig's four locating sockets
            a = math.radians(45 + i * 90)
            k.box((0.05, 0.004, 0.05), (px + math.cos(a) * 0.44, py + 0.002, pz + math.sin(a) * 0.44), "steel:" + shade(IRON, 0.6), (0, 45 - i * 90, 0), bevel=0, keep=True, faces="Y")
    for s in (-1, 1):  # the strip lamps inside the mouth's posts
        k.box((0.02, 1.88, 0.07), (s * 1.292, 1.40, 0.72), DARK, bevel=0, keep=1, faces="xXzZ")
        k.box((0.02, 1.80, 0.035), (s * 1.278, 1.40, 0.72), "lamp:" + LAMP, bevel=0, keep=1, faces="xXzZ")


# --- The overseer's head ----------------------------------------------------------------------------

def _head(k: Kit) -> None:
    """A sensor head on a yoke: one survey lens, a rangefinder window, a work lamp on an outrigger."""
    k.part("Head")
    if k.far:
        k.box((0.50, 0.34, 0.68), (0, 0.02, 0.02), SHELL, bevel=0, keep=True)
        return
    # Neck and yoke (the neck turns in the mast's pan bearing).
    k.lathe([(0.05, -0.30), (0.05, -0.20)], (0, 0, 0), "steel:" + STEEL, seg=6, keep=1, caps=False)
    k.box((0.61, 0.04, 0.14), (0, -0.20, 0), DARK, bevel=0, keep=1)
    for sx in (-1, 1):
        k.box((0.035, 0.26, 0.13), (sx * 0.2875, -0.07, 0), DARK, bevel=0, keep=1)
        k.cyl(0.055, 0.03, (sx * 0.315, 0.0, 0), CAST, (0, 0, 90), bevel=0, seg=6, keep=False)
    # The housing: cream body, a finned back, a short hood over the lens.
    k.box((0.52, 0.34, 0.56), (0, 0.02, 0.05), "paint:" + CREAM, bevel=0.04, keep=True)
    k.box((0.46, 0.28, 0.12), (0, 0.02, -0.28), "worn:" + STEEL_D, bevel=0, keep=1)
    if k.near:
        for i in range(5):
            k.box((0.014, 0.30, 0.10), (-0.18 + i * 0.09, 0.02, -0.295), "steel:" + STEEL_M, bevel=0, keep=True, faces="xXzyY")
    k.box((0.54, 0.02, 0.22), (0, 0.20, 0.31), FRAME_D, bevel=0, keep=1)
    for sx in (-1, 1):
        k.box((0.016, 0.08, 0.14), (sx * 0.262, 0.15, 0.35), FRAME_D, bevel=0, keep=False, faces="xXzZ")
    k.box((0.525, 0.05, 0.12), (0, 0.02, -0.08), FRAME, bevel=0, keep=1, faces="xXY")  # a teal band
    k.box((0.26, 0.22, 0.006), (-0.06, 0.191, 0.0), "panel:" + CREAM_D, (-90, 0, 0), bevel=0, fit=True, keep=False, faces="xXyYZ")
    # The face plate and its optics. Nothing here is a pair.
    fz = 0.33
    k.box((0.46, 0.28, 0.016), (0, 0.02, fz + 0.006), "worn:" + STEEL_M, bevel=0, keep=1, faces="ZxXyY")
    lx, ly = -0.09, 0.02
    if k.near:
        k.lathe([(0.118, 0.0), (0.118, 0.09), (0.128, 0.09)], (lx, ly, fz + 0.012), "worn:" + STEEL_M, (90, 0, 0), seg=14, keep=True, caps=False, crease=30.0)
        k.lathe([(0.128, 0.09), (0.128, 0.12), (0.10, 0.12), (0.094, 0.095)], (lx, ly, fz + 0.012), "steel:" + STEEL, (90, 0, 0), seg=14, keep=True, caps=False, crease=30.0)
        k.lathe([(0.094, 0.0), (0.058, 0.0)], (lx, ly, fz + 0.1075), "paint:1b2c3a", (90, 0, 0), seg=14, keep=True, caps=False)
        k.lathe([(0.058, -0.004), (0.0, -0.012)], (lx, ly, fz + 0.1075), "paint:2c4a5e", (90, 0, 0), seg=14, keep=True, caps=False)
    else:
        k.lathe([(0.122, 0.0), (0.122, 0.12), (0.095, 0.12)], (lx, ly, fz + 0.012), "worn:" + STEEL_D, (90, 0, 0), seg=14, keep=True, caps=False, crease=30.0)
        k.lathe([(0.095, 0.0), (0.0, 0.0)], (lx, ly, fz + 0.131), "paint:16222d", (90, 0, 0), seg=14, keep=True, caps=False)
    k.box((0.11, 0.06, 0.03), (0.14, -0.055, fz + 0.02), "worn:" + STEEL_D, bevel=0, keep=False, faces="ZxXyY")
    k.quad((0.085, 0.036), (0.14, -0.055, fz + 0.0355), GLASS, keep=False)
    k.box((0.03, 0.03, 0.01), (0.18, 0.10, fz + 0.016), "pilot:" + AMBER, bevel=0, keep=False, faces="ZxXyY")
    k.quad((0.08, 0.025), (0.115, 0.10, fz + 0.0145), "paint:fff3d8@label", keep=False)
    # The work lamp on its outrigger, tipped down at the pad.
    k.box((0.12, 0.035, 0.06), (0.31, 0.10, 0.14), DARK, bevel=0, keep=1)
    k.push((0.41, 0.09, 0.17), (16, 0, 0))
    k.box((0.16, 0.16, 0.14), (0, 0, 0), "worn:" + STEEL_D, bevel=0, keep=1)
    k.box((0.18, 0.18, 0.02), (0, 0, 0.075), DARK, bevel=0, keep=False, faces="ZxXyY")
    k.box((0.14, 0.14, 0.012), (0, 0, 0.084), "lamp:" + LAMP, bevel=0, keep=1, faces="ZxXyY")
    if k.near:
        for i in range(3):
            k.box((0.14, 0.14, 0.008), (0, 0, -0.078 - i * 0.016), "steel:" + STEEL_M, bevel=0, keep=True, faces="xXyYz")
    k.pop()
    # A whip aerial, the cable from the back down to the neck, the maker's plate.
    k.box((0.012, 0.30, 0.012), (-0.18, 0.34, -0.16), "steel:" + STEEL_D, bevel=0, keep=False, faces="xXzZ")
    k.box((0.04, 0.03, 0.04), (-0.18, 0.20, -0.16), DARK, bevel=0, keep=False, faces="xXzZY")
    k.tube([(0.10, -0.06, -0.34), (0.10, -0.16, -0.44), (0.04, -0.29, -0.07)], 0.016, "rubber:" + RUBBER, seg=4, bend=0.1, keep=False)
    k.quad((0.18, 0.05), (-0.2615, 0.09, 0.14), "paint:fff3d8@label", (0, -90, 0), keep=False)
    _stud(k, (-0.26, -0.10, 0.26), (-1, 0, 0), 0.013)
    _stud(k, (-0.26, -0.10, -0.14), (-1, 0, 0), 0.013)


# --- The arms ---------------------------------------------------------------------------------------

def _arm_base(k: Kit) -> None:
    """The turret: a bolted foot, the slewing ring, the waist casting, the shoulder's cheek and motor."""
    k.part("ArmBase")
    if k.far:
        k.cyl(0.2, 0.5, (0, 0.25, 0), ARM, bevel=0, seg=8, keep=True)
        return
    if k.low:
        k.lathe([(0.27, 0.0), (0.27, 0.05), (0.20, 0.11), (0.16, 0.30), (0.0, 0.30)], (0, 0, 0), ARM, seg=12, keep=True, caps=False)
        k.lathe([(0.272, 0.0), (0.272, 0.052)], (0, 0, 0), DARK, seg=12, keep=True, caps=False)
        k.prism(_link(0.125, 0.135, 0.20, 2), 0.08, (0, SHOULDER, 0.11), ARM, (0, 0, 180), keep=True)
        k.box((0.13, 0.13, 0.14), (0, SHOULDER, -0.195), DARK, bevel=0, keep=True)
        return
    k.lathe([(0.27, 0.0), (0.27, 0.04), (0.215, 0.04), (0.215, 0.115), (0.19, 0.115)], (0, 0, 0), DARK, seg=12, keep=True, caps=False)
    _ring(k, (0, 0.04, 0), 0.243, 5, r=0.016)
    k.lathe([(0.19, 0.115), (0.185, 0.20), (0.15, 0.29), (0.10, 0.31), (0.0, 0.31)], (0, 0, 0), ARM, seg=12, keep=True, caps=False)
    # One cheek on the +Z side carries the shoulder; the upper arm sits against it.
    k.prism(_link(0.125, 0.135, 0.20, 4), 0.08, (0, SHOULDER, 0.11), ARM, (0, 0, 180), keep=True)
    k.cyl(0.10, 0.03, (0, SHOULDER, 0.158), "worn:" + STEEL_D, (90, 0, 0), bevel=0, seg=10, keep=True)
    _ring(k, (0, SHOULDER, 0.173), 0.07, 4, "z", r=0.012)
    # The shoulder's motor on the far side, and the waist's motor low at the back.
    k.cyl(0.075, 0.14, (0, SHOULDER, -0.195), DARK, (90, 0, 0), bevel=0, seg=8, keep=True)
    k.cyl(0.082, 0.015, (0, SHOULDER, -0.27), "steel:" + STEEL_M, (90, 0, 0), bevel=0, seg=8, keep=True)
    k.box((0.13, 0.12, 0.12), (0.19, 0.22, 0), DARK, bevel=0, keep=True)
    k.quad((0.08, 0.03), (0.2565, 0.23, 0), "paint:fff3d8@label", (0, 90, 0), keep=True)
    k.tube([(0.22, 0.28, 0.0), (0.22, 0.42, -0.14), (0.06, 0.44, -0.22)], 0.014, "rubber:" + RUBBER, seg=4, bend=0.07, keep=True)


def _arm_upper(k: Kit) -> None:
    k.part("Upper")
    if k.far:
        k.box((0.16, UPPER, 0.12), (0, UPPER / 2, 0), ARM, bevel=0, keep=True)
        return
    n = 4 if k.near else 2
    # The shoulder's hub and the cast link, pocketed on its open side.
    k.cyl(0.115, 0.14, (0, 0, -0.005), "worn:" + STEEL_D, (90, 0, 0), bevel=0, seg=10, keep=1)
    k.prism(_link(0.105, 0.085, UPPER, n), 0.10, (0, 0, -0.005), ARM, keep=True)
    k.prism([(-0.045, 0.16), (0.045, 0.16), (0.035, 0.72), (-0.035, 0.72)], 0.012, (0, 0, -0.058), ARM_W, keep=False)
    # The elbow: the pin's cap this side, its motor on the fore arm's side.
    k.cyl(0.078, 0.03, (0, UPPER, -0.062), "worn:" + STEEL_D, (90, 0, 0), bevel=0, seg=8, keep=False)
    _ring(k, (0, UPPER, -0.077), 0.052, 3, "-z", r=0.011)
    # The cable loop standing off the back of the link, in two saddles.
    if k.near:
        k.tube([(0.07, 0.10, 0.0), (0.165, 0.24, 0.0), (0.15, 0.66, 0.0), (0.07, 0.86, 0.02)], 0.016, "rubber:" + RUBBER, seg=4, bend=0.10, keep=True)
    else:
        k.tube([(0.07, 0.10, 0.0), (0.17, 0.45, 0.0), (0.07, 0.86, 0.02)], 0.016, "rubber:" + RUBBER, seg=4, bend=0.2, keep=True)
    for y in (0.30, 0.60):
        k.box((0.09, 0.03, 0.05), (0.125, y, 0.0), "steel:" + STEEL_D, bevel=0, keep=False, faces="yYzZX")
    k.quad((0.10, 0.03), (0, 0.30, 0.0455), "paint:ffffff@marks", keep=False)


def _arm_fore(k: Kit) -> None:
    k.part("Fore")
    if k.far:
        k.box((0.12, FORE, 0.10), (0, FORE / 2, 0.08), ARM, bevel=0, keep=True)
        return
    n = 4 if k.near else 2
    zc = 0.095  # the fore arm rides beside the upper arm, on the cheek's side
    k.cyl(0.092, 0.11, (0, 0, zc), "worn:" + STEEL_D, (90, 0, 0), bevel=0, seg=10, keep=1)
    k.cyl(0.066, 0.10, (0, 0, zc + 0.10), DARK, (90, 0, 0), bevel=0, seg=8, keep=False)  # the elbow's motor
    k.prism(_link(0.082, 0.058, 0.56, n), 0.085, (0, 0, zc), ARM, keep=True)
    k.prism([(-0.035, 0.13), (0.035, 0.13), (0.024, 0.46), (-0.024, 0.46)], 0.01, (0, 0, zc + 0.045), ARM_W, keep=False)
    # The wrist swings the tool back onto the arm's centre line: roll housing, flange, gripper.
    k.box((0.10, 0.10, 0.13), (0, 0.585, 0.045), "worn:" + STEEL_D, bevel=0, keep=1)
    if k.near:
        k.lathe([(0.052, 0.63), (0.052, 0.735), (0.066, 0.735), (0.066, 0.757)], (0, 0, 0), DARK, seg=8, keep=True, caps=False)
    else:
        k.lathe([(0.055, 0.63), (0.055, 0.757)], (0, 0, 0), DARK, seg=10, keep=True, caps=False)
    k.box((0.16, 0.055, 0.075), (0, 0.782, 0), "worn:" + STEEL_M, bevel=0, keep=1)
    for sx in (-1, 1):  # two parallel jaws with rubber pads, closing on the centre line
        k.box((0.022, 0.135, 0.05), (sx * 0.05, 0.872, 0), "steel:" + STEEL, (0, 0, sx * 7.0), bevel=0, keep=1)
        k.box((0.010, 0.05, 0.045), (sx * 0.031, 0.913, 0), "rubber:" + RUBBER, (0, 0, sx * 7.0), bevel=0, keep=False, faces="xXzZy")
    k.box((0.03, 0.03, 0.012), (0, 0.60, 0.114), "pilot:" + WARM, bevel=0, keep=1, faces="ZxXyY")
    # The tool's air line, looped clear of the wrist.
    k.tube([(0.05, 0.10, zc), (0.135, 0.24, zc), (0.10, 0.56, zc - 0.03), (0.06, 0.77, 0.0)], 0.011, "rubber:" + RUBBER, seg=4, bend=0.09, keep=False)


# --- The workpiece: a small tracked carrier, built up in three stages -----------------------------------

def _chassis(k: Kit) -> None:
    k.part("Chassis")
    if k.far:
        k.box((0.64, 0.34, 0.62), (0, 0.17, 0), DARK, bevel=0, keep=True)
        return
    n = 5 if k.near else 2
    for sx in (-1, 1):
        x = sx * 0.265
        # A track: the belt round its run, the side plate, the sprocket, the idler and a road wheel.
        k.prism(_link(0.105, 0.105, 0.45, n), 0.15, (x, 0.105, -0.225), "rubber:" + RUBBER, (0, 90, 90), keep=True)
        k.prism(_link(0.072, 0.072, 0.45, 3 if k.near else 2), 0.02, (x + sx * 0.07, 0.105, -0.225), "worn:" + STEEL_D, (0, 90, 90), keep=1)
        for z, r in ((-0.225, 0.058), (0.225, 0.058), (0.0, 0.042)):
            k.cyl(r, 0.02, (x + sx * 0.085, 0.105, z), "steel:" + STEEL_M, (0, 0, 90), bevel=0, seg=7, keep=False)
        k.box((0.16, 0.012, 0.52), (x, 0.222, 0), "worn:" + STEEL_M, bevel=0, keep=1)  # the guard
        if k.near:  # cleats round the front of the belt
            for i in range(5):
                a = math.radians(-60 + i * 30)
                k.box((0.152, 0.012, 0.03), (x, 0.105 + math.sin(a) * 0.107, 0.225 + math.cos(a) * 0.107), "rubber:" + shade(RUBBER, 1.8), (-math.degrees(a), 0, 0), bevel=0, keep=True, faces="xXZyY")
    # The frame between the tracks: its box, the deck the housing bolts to, the drive.
    k.box((0.34, 0.11, 0.50), (0, 0.19, 0), "worn:" + STEEL_D, bevel=0, keep=True, faces="zZyY")
    k.box((0.52, 0.02, 0.48), (0, 0.335, 0), "plate:" + STEEL_M, bevel=0, keep=True)
    for sx in (-1, 1):
        k.box((0.03, 0.10, 0.44), (sx * 0.15, 0.28, 0), DARK, bevel=0, keep=1, faces="xXzZ")
    k.cyl(0.05, 0.27, (0, 0.275, -0.17), "steel:" + STEEL_D, (0, 0, 90), bevel=0, seg=6, keep=False)
    k.box((0.12, 0.07, 0.12), (0, 0.285, 0.10), "paint:" + TEAL_D, bevel=0, keep=False, faces="xXzZ")
    for sx in (-1, 1):
        for sz in (-1, 1):
            _stud(k, (sx * 0.22, 0.345, sz * 0.20), (0, 1, 0), 0.012)
    k.box((0.30, 0.04, 0.03), (0, 0.20, 0.265), "steel:" + STEEL_M, bevel=0, keep=False)  # tow bar


def _housing(k: Kit) -> None:
    k.part("Housing")
    if k.far:
        k.box((0.62, 0.36, 0.54), (0, 0.48, 0), SHELL, bevel=0, keep=True)
        return
    k.box((0.62, 0.36, 0.54), (0, 0.48, 0), "paint:" + CREAM, bevel=0.04, keep=True)
    k.box((0.63, 0.05, 0.55), (0, 0.345, 0), "paint:" + TEAL_D, bevel=0, keep=1, faces="xXzZ")
    for sx in (-1, 1):
        k.box((0.40, 0.20, 0.012), (sx * 0.311, 0.50, 0), "panel:" + CREAM_D, (0, sx * 90, 0), bevel=0, fit=True, keep=False, faces="ZxXyY")
        _bar_handle(k, 0.14, (sx * 0.317, 0.575, 0.0), (0, sx * 90, 90), stand=0.025)
    _louvre(k, 0.30, 0.14, (0, 0.50, -0.272), "paint:" + CREAM_D, (0, 180, 0), slats=3)
    # The front's mounting face, where the sensor bar bolts on in the last stage.
    k.box((0.46, 0.11, 0.006), (0, 0.50, 0.271), "steel:" + STEEL_D, bevel=0, keep=1, faces="Z")
    k.box((0.07, 0.05, 0.012), (0.12, 0.50, 0.276), DARK, bevel=0, keep=False, faces="ZxXyY")
    _stud(k, (-0.19, 0.50, 0.274), (0, 0, 1), 0.011)
    _stud(k, (0.20, 0.50, 0.274), (0, 0, 1), 0.011)
    k.box((0.36, 0.30, 0.004), (0, 0.6605, -0.02), "panel:" + CREAM_D, (-90, 0, 0), bevel=0, fit=True, keep=False, faces="Z")
    k.quad((0.12, 0.03), (-0.20, 0.661, 0.22), "paint:fff3d8@label", (-90, 0, 0), keep=False)


def _visor(k: Kit) -> None:
    """The last stage: the sensor bar across the front and the bumper under it. No face."""
    k.part("Visor")
    if k.far:
        k.box((0.52, 0.16, 0.06), (0, 0.49, 0.29), DARK, bevel=0, keep=True)
        return
    k.box((0.52, 0.15, 0.06), (0, 0.50, 0.292), DARK, bevel=0.012, keep=True)
    k.quad((0.34, 0.06), (-0.06, 0.50, 0.3225), GLASS, keep=1)
    k.box((0.05, 0.035, 0.01), (0.185, 0.50, 0.324), "pilot:" + AMBER, bevel=0, keep=1, faces="ZxXyY")
    k.box((0.56, 0.05, 0.04), (0, 0.36, 0.30), "worn:" + STEEL_M, bevel=0, keep=1)
    for sx in (-1, 1):
        k.box((0.03, 0.04, 0.05), (sx * 0.20, 0.36, 0.275), DARK, bevel=0, keep=False, faces="xXyY")


def build(k: Kit) -> None:
    _shell(k)
    _bay(k)
    _head(k)
    _arm_base(k)
    _arm_upper(k)
    _arm_fore(k)
    _chassis(k)
    _housing(k)
    _visor(k)
