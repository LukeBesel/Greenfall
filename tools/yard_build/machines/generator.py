"""The yard's generator (YardArt.dress_board, the "generator" build): an old settlers' diesel set.

Its frame: the long side along X, origin on the ground under the middle of the skid. The control
box is at the -X end (its face looks along -X; in the yard that is toward the player) and the
radiator and fan at the +X end. What the game relies on and this keeps: the solid is
1.45 x 1.1 x 0.85 round (0, 0.55, 0); nothing but the power cable leaves it sideways (the cable
runs off from the control box to about (-1.5, 0.03, 0.6), toward the lean-to); the exhaust tops out
under 1.6 m; the small status light hangs at (-0.8, 0.62, -0.1), in front of the pilot lamp.

One part, `Generator`: it only stands once it is built, and built means running.
"""
import math

from kit import *  # noqa: F401,F403
from kit import _rot_to as kit_rot

NAME = "generator"

DECK = 0.14          # top of the skid's drip tray
AX = 0.40            # the crank's height
ENG = 0.18           # the engine block's centre along X
FRAME_Z = 0.345      # the tube frame's sides
FRAME_Y = 1.14


def _stud(k: Kit, pos, normal, r=0.011) -> None:
    if k.near:
        k.cyl(r, r * 0.9, pos, "steel:" + STEEL_M, kit_rot(normal), bevel=0, seg=6, keep=True)


def _skid(k: Kit) -> None:
    iron = "worn:" + shade(GRAPHITE, 1.3)
    for sz in (-1, 1):
        k.box((1.46, 0.12, 0.07), (0, 0.06, sz * 0.33), iron, bevel=0.012, keep=True)
    k.box((1.34, 0.02, 0.62), (0, DECK - 0.01, 0), "plate:" + STEEL_M, bevel=0, keep=True)
    if k.far:
        return
    for x in (-0.60, -0.05, 0.56):
        k.box((0.08, 0.07, 0.60), (x, 0.085, 0), "steel:" + GRAPHITE, bevel=0, keep=1)
    for sx in (-1, 1):
        for sz in (-1, 1):  # lifting lugs with their shackle pins, the runners' turned-up toes
            k.box((0.07, 0.085, 0.022), (sx * 0.64, 0.155, sz * 0.33), "worn:" + STEEL_M, bevel=0.006, keep=False)
            k.cyl(0.017, 0.05, (sx * 0.64, 0.165, sz * 0.33), "steel:" + shade(IRON, 0.7), (90, 0, 0), bevel=0, seg=6, keep=False)
            k.box((0.05, 0.03, 0.075), (sx * 0.745, 0.105, sz * 0.33), iron, (0, 0, sx * 38), bevel=0, keep=False)
    # an oil stain and a drip tin under the sump
    k.box((0.20, 0.035, 0.15), (0.30, DECK + 0.0175, -0.215), "rusty:" + STEEL_M, (0, 12, 0), bevel=0.004)


def _engine(k: Kit) -> None:
    green = "worn:" + GREEN
    cast = "worn:" + STEEL_D
    # bearers, sump, block, head, rocker cover
    for sz in (-1, 1):
        k.box((0.54, 0.05, 0.06), (ENG, DECK + 0.025, sz * 0.15), "steel:" + GRAPHITE, bevel=0, keep=1)
    k.box((0.44, 0.09, 0.24), (ENG, 0.225, 0), "rusty:" + shade(GREEN, 0.8), bevel=0.02, keep=1)
    k.box((0.50, 0.30, 0.32), (ENG, 0.41, 0), green, bevel=0.022, keep=True)
    k.box((0.48, 0.09, 0.28), (ENG, 0.60, 0), "chipped:" + GREEN_L, bevel=0.012, keep=True)
    k.box((0.44, 0.075, 0.17), (ENG, 0.68, 0), "worn:" + STEEL_M, bevel=0.028, keep=1)
    if k.far:
        return
    for sx in (-1, 1):
        for sz in (-1, 1):
            _stud(k, (ENG + sx * 0.17, 0.7175, sz * 0.045), (0, 1, 0))
    k.cyl(0.026, 0.035, (ENG - 0.13, 0.73, 0), "steel:" + BRASS, bevel=0.006, seg=8)  # oil filler
    for i in range(6):  # head bolts along both edges
        for sz in (-1, 1):
            _stud(k, (ENG - 0.20 + i * 0.08, 0.645, sz * 0.115), (0, 1, 0), r=0.012)
    # +Z side: a bolted inspection cover, the injection pump and its three lines, filters, dipstick
    k.box((0.24, 0.15, 0.012), (ENG - 0.06, 0.40, 0.164), "panel:" + GREEN_L, bevel=0.004, fit=True, keep=1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            _stud(k, (ENG - 0.06 + sx * 0.10, 0.40 + sy * 0.055, 0.171), (0, 0, 1), r=0.009)
    k.box((0.19, 0.09, 0.075), (ENG - 0.04, 0.535, 0.195), cast, bevel=0.012, keep=1)
    for i in range(3):
        x = ENG - 0.10 + i * 0.06
        k.cyl(0.011, 0.02, (x, 0.59, 0.20), "steel:" + BRASS, bevel=0, seg=6, keep=False)
        k.tube([(x, 0.60, 0.20), (x, 0.70, 0.20), (ENG - 0.14 + i * 0.14, 0.73, 0.11), (ENG - 0.14 + i * 0.14, 0.66, 0.105)], 0.006, "steel:" + COPPER, seg=5, bend=0.03, keep=False)
    k.cyl(0.046, 0.13, (ENG + 0.17, 0.36, 0.205), "chipped:" + CREAM_D, bevel=0.012, seg=10, keep=1)  # oil filter
    k.cyl(0.03, 0.02, (ENG + 0.17, 0.435, 0.205), cast, bevel=0, seg=8, keep=False)
    k.box((0.06, 0.03, 0.05), (ENG + 0.17, 0.45, 0.18), cast, bevel=0, keep=False)
    k.tube([(ENG + 0.06, 0.27, 0.165), (ENG + 0.06, 0.50, 0.185)], 0.006, "steel:" + STEEL, seg=5, keep=False)  # dipstick
    k.cyl(0.013, 0.012, (ENG + 0.06, 0.505, 0.186), "paint:" + OCHRE, bevel=0, seg=6, keep=False)
    # the oil-bath air cleaner on its elbow
    k.tube([(ENG + 0.12, 0.62, 0.13), (ENG + 0.12, 0.62, 0.215), (ENG + 0.12, 0.74, 0.215)], 0.026, cast, seg=8, bend=0.04, keep=1)
    k.lathe([(0.062, 0.0), (0.078, 0.012), (0.078, 0.075), (0.083, 0.08), (0.083, 0.10), (0.078, 0.105), (0.078, 0.15), (0.05, 0.172), (0.018, 0.176)],
        (ENG + 0.12, 0.735, 0.215), "chipped:" + TEAL, seg=12, keep=1)
    k.cyl(0.014, 0.02, (ENG + 0.12, 0.92, 0.215), "steel:" + STEEL, bevel=0, seg=6, keep=False)
    # -Z side: the exhaust manifold, the starter motor, the dynamo and its belt guard
    k.box((0.40, 0.06, 0.06), (ENG, 0.60, -0.17), "rust:" + mix(RUST, GRAPHITE, 0.35), bevel=0.014, keep=1)
    for i in range(3):
        k.box((0.05, 0.07, 0.03), (ENG - 0.14 + i * 0.14, 0.60, -0.15), "rust:" + mix(RUST, GRAPHITE, 0.5), bevel=0, keep=False)
    k.cyl(0.05, 0.20, (ENG - 0.10, 0.33, -0.205), cast, (0, 0, 90), bevel=0.012, seg=10, keep=1)
    k.cyl(0.032, 0.07, (ENG + 0.03, 0.33, -0.205), "steel:" + STEEL_M, (0, 0, 90), bevel=0.008, seg=8, keep=False)
    k.box((0.07, 0.05, 0.05), (ENG - 0.10, 0.385, -0.205), "rubber:" + IRON, bevel=0.008, keep=False)
    k.cyl(0.042, 0.13, (ENG + 0.17, 0.50, -0.20), "chipped:" + GREEN_L, (0, 0, 90), bevel=0.01, seg=10, keep=1)
    k.box((0.022, 0.26, 0.11), (ENG + 0.262, 0.45, -0.17), "chipped:" + shade(OCHRE, 0.85), bevel=0.006, keep=1)
    k.hazard((0.10, 0.045), (ENG + 0.2745, 0.52, -0.17), (0, 90, 0))


def _alternator(k: Kit) -> None:
    cast = "worn:" + STEEL_D
    # flywheel housing, the alternator's drum between two end rings, its end bell and foot
    k.lathe([(0.17, -0.055), (0.215, -0.045), (0.215, 0.045), (0.19, 0.055)], (-0.105, AX, 0), cast, (0, 0, -90), seg=16, keep=True)
    k.cyl(0.18, 0.29, (-0.305, AX, 0), "chipped:" + mix(TEAL, GREEN_L, 0.3), (0, 0, 90), bevel=0.012, seg=16, keep=True)
    k.box((0.26, 0.09, 0.30), (-0.305, 0.19, 0), cast, bevel=0.012, keep=1)
    if k.far:
        return
    for x in (-0.185, -0.425):
        k.cyl(0.19, 0.03, (x, AX, 0), cast, (0, 0, 90), bevel=0.006, seg=16, keep=1)
    k.lathe([(0.185, 0.0), (0.185, 0.02), (0.13, 0.06), (0.075, 0.07)], (-0.44, AX, 0), cast, (0, 0, 90), seg=16, keep=1)
    k.cyl(0.11, 0.012, (-0.502, AX, 0), "perf:" + shade(IRON, 0.8), (0, 0, 90), bevel=0, seg=12, keep=False)
    for i in range(6):  # the drum's long through-bolts
        a = math.radians(30 + i * 60)
        k.cyl(0.009, 0.31, (-0.305, AX + math.sin(a) * 0.187, math.cos(a) * 0.187), "steel:" + STEEL_M, (0, 0, 90), bevel=0, seg=5, keep=False)
    # cooling slots (a dark band of louvres) on the side that shows, the rating plate, the terminal box
    k.vent(0.16, 0.10, (-0.305, AX + 0.02, 0.177), "chipped:" + TEAL_D, slats=4, depth=0.016)
    k.box((0.09, 0.05, 0.006), (-0.305, AX + 0.135, 0.118), "steel:" + STEEL, (-49, 0, 0), bevel=0, keep=False)
    k.box((0.15, 0.08, 0.13), (-0.305, AX + 0.21, 0), "worn:" + GRAPHITE, bevel=0.014, keep=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            _stud(k, (-0.305 + sx * 0.055, AX + 0.252, sz * 0.045), (0, 1, 0), r=0.008)
    k.tube([(-0.38, AX + 0.21, 0), (-0.47, AX + 0.21, 0), (-0.52, AX + 0.19, 0.05), (-0.56, AX + 0.19, 0.05)], 0.018, "steel:" + STEEL_M, seg=6, bend=0.03, keep=False)
    # the starting battery in its tray, its lead to the starter under the block
    k.box((0.24, 0.02, 0.13), (-0.30, DECK + 0.01, 0.245), "steel:" + GRAPHITE, bevel=0, keep=False)
    k.box((0.22, 0.15, 0.11), (-0.30, DECK + 0.095, 0.245), "rubber:" + mix(IRON, NAVY, 0.4), bevel=0.012, keep=1)
    k.box((0.225, 0.02, 0.115), (-0.30, DECK + 0.15, 0.245), "rubber:" + RUBBER, bevel=0.004, keep=False)
    for x in (-0.37, -0.23):
        k.cyl(0.012, 0.028, (x, DECK + 0.172, 0.245), "steel:" + BRASS, bevel=0, seg=6, keep=False)
    k.tube([(-0.23, DECK + 0.18, 0.245), (-0.17, DECK + 0.20, 0.25), (-0.13, DECK + 0.05, 0.24), (0.02, DECK + 0.03, 0.10)], 0.009, "rubber:" + RUBBER, seg=5, bend=0.03, keep=False)


def _radiator(k: Kit) -> None:
    teal = "chipped:" + TEAL
    x = 0.565
    k.box((0.07, 0.44, 0.46), (x, 0.45, 0), "steel:" + shade(IRON, 0.75), bevel=0, keep=True)
    k.box((0.10, 0.075, 0.50), (x, 0.705, 0), teal, bevel=0.016, keep=True)
    k.box((0.10, 0.06, 0.50), (x, 0.205, 0), "rusty:" + TEAL_D, bevel=0.012, keep=1)
    if k.far:
        return
    for sz in (-1, 1):
        k.box((0.10, 0.45, 0.035), (x, 0.455, sz * 0.2475), teal, bevel=0.008, keep=1)
        k.box((0.05, 0.05, 0.05), (x, DECK + 0.025, sz * 0.20), "steel:" + GRAPHITE, bevel=0, keep=False)
    # the core's face under a wire guard: perforated sheet, a ring and two cross wires
    k.box((0.008, 0.43, 0.455), (x + 0.039, 0.455, 0), "perf:" + STEEL_D, bevel=0, keep=1)
    k.lathe([(0.185, 0.0), (0.20, 0.0), (0.20, 0.014), (0.185, 0.014)], (x + 0.044, 0.455, 0), "steel:" + STEEL_M, (0, 0, -90), seg=16, caps=False, keep=False)
    k.box((0.012, 0.016, 0.455), (x + 0.05, 0.455, 0), "steel:" + STEEL_M, bevel=0, keep=False)
    k.box((0.012, 0.43, 0.016), (x + 0.05, 0.455, 0), "steel:" + STEEL_M, bevel=0, keep=False)
    k.cyl(0.03, 0.03, (x, 0.755, 0.13), "steel:" + BRASS, bevel=0.008, seg=8)
    k.box((0.07, 0.04, 0.006), (x + 0.052, 0.705, -0.12), "steel:" + STEEL, bevel=0, keep=False)
    # the fan cowl between the block and the core, marked where the blades turn
    k.cyl(0.205, 0.075, (0.495, 0.455, 0), teal, (0, 0, 90), bevel=0.008, seg=16, keep=1)
    k.hazard((0.20, 0.035), (0.495, 0.662, 0), (-90, 90, 0))
    k.cyl(0.05, 0.05, (0.445, 0.455, 0), "steel:" + STEEL_M, (0, 0, 90), bevel=0, seg=8, keep=False)
    # hoses: top to the head, bottom to the water pump
    k.tube([(x - 0.01, 0.70, -0.14), (0.47, 0.745, -0.14), (0.41, 0.70, -0.10), (0.40, 0.63, -0.09)], 0.022, "rubber:" + RUBBER, seg=6, bend=0.04, keep=False)
    k.tube([(x - 0.01, 0.215, 0.13), (0.47, 0.215, 0.14), (0.42, 0.28, 0.14)], 0.02, "rubber:" + RUBBER, seg=6, bend=0.04, keep=False)
    for hx, hy, hz in ((0.515, 0.722, -0.14), (0.50, 0.215, 0.135)):
        k.cyl(0.026, 0.014, (hx, hy, hz), "steel:" + STEEL, (0, 0, 90), bevel=0, seg=8, keep=False)


def _tank(k: Kit) -> None:
    ty = 0.94
    k.lathe([(0.085, -0.27), (0.125, -0.255), (0.14, -0.225), (0.14, 0.225), (0.125, 0.255), (0.085, 0.27)], (-0.28, ty, 0), "worn:" + CREAM, (0, 0, 90), seg=16, keep=True)
    if k.far:
        return
    for x in (-0.44, -0.12):  # straps over the tank down to the cradle bars
        k.cyl(0.145, 0.03, (x, ty, 0), "rusty:" + TEAL_D, (0, 0, 90), bevel=0, seg=16, keep=1)
        k.box((0.035, 0.035, 2 * FRAME_Z), (x, 0.78, 0), "chipped:" + TEAL, bevel=0, keep=1)
        k.box((0.03, 0.045, 0.20), (x, 0.815, 0), "worn:" + STEEL_D, bevel=0, keep=False)
        _stud(k, (x, ty, 0.147), (0, 0, 1), r=0.012)
    k.cyl(0.034, 0.02, (-0.16, ty + 0.145, 0), "steel:" + STEEL_M, bevel=0, seg=8, keep=False)
    k.cyl(0.04, 0.03, (-0.16, ty + 0.165, 0), "steel:" + BRASS, bevel=0.008, seg=10, keep=1)
    # sight tube on the end that faces the control box, a patch plate, the fuel line down to the pump
    k.tube([(-0.545, ty - 0.09, 0.05), (-0.565, ty - 0.09, 0.05), (-0.565, ty + 0.09, 0.05), (-0.545, ty + 0.09, 0.05)], 0.007, "steel:" + mix(OCHRE, CREAM, 0.5), seg=5, bend=0.012, keep=False)
    k.box((0.13, 0.09, 0.008), (-0.33, ty + 0.03, 0.137), "rusty:" + CREAM_D, (-12, 0, 0), bevel=0, keep=False)
    for sx in (-1, 1):
        _stud(k, (-0.33 + sx * 0.05, ty + 0.03, 0.143), (0, 0.2, 1), r=0.008)
    k.cyl(0.014, 0.03, (-0.04, ty - 0.135, 0.03), "steel:" + BRASS, bevel=0, seg=6, keep=False)
    k.tube([(-0.04, ty - 0.14, 0.03), (-0.04, 0.72, 0.03), (0.0, 0.66, 0.20), (0.06, 0.56, 0.235), (0.10, 0.56, 0.235)], 0.007, "steel:" + COPPER, seg=5, bend=0.04, keep=False)


def _exhaust(k: Kit) -> None:
    hot = "rust:" + mix(RUST, GRAPHITE, 0.45)
    ex, ez = ENG + 0.26, -0.235
    k.tube([(ENG + 0.19, 0.60, -0.17), (ex, 0.60, ez), (ex, 0.80, ez)], 0.03, hot, seg=8, bend=0.05, keep=1)
    k.cyl(0.03, 0.72, (ex, 1.10, ez), hot, bevel=0, seg=8, keep=True)
    k.lathe([(0.035, 0.0), (0.075, 0.03), (0.075, 0.31), (0.035, 0.34)], (ex, 0.84, ez), "rust:" + mix(RUST, STEEL_D, 0.5), seg=12, keep=True)
    if k.far:
        return
    for y in (0.90, 1.12):
        k.cyl(0.079, 0.022, (ex, y, ez), "worn:" + STEEL_D, bevel=0, seg=12, keep=False)
    # the muffler's stay to the frame's top rail, and the rain cap: a weighted flap, tipped open
    k.box((0.02, 0.02, 0.12), (ex, FRAME_Y - 0.02, ez - 0.055), "steel:" + STEEL_D, bevel=0, keep=False)
    k.cyl(0.034, 0.03, (ex, 1.445, ez), "worn:" + STEEL_D, bevel=0, seg=8, keep=False)
    k.push((ex + 0.034, 1.468, ez), (0, 0, 32))
    k.cyl(0.044, 0.008, (-0.036, 0, 0), "worn:" + STEEL_D, bevel=0, seg=10, keep=1)
    k.box((0.05, 0.012, 0.022), (0.022, 0.002, 0), "steel:" + STEEL_D, bevel=0, keep=False)
    k.cyl(0.016, 0.03, (0.05, 0.0, 0), "steel:" + STEEL_M, (90, 0, 0), bevel=0, seg=6, keep=False)
    k.pop()


def _frame(k: Kit) -> None:
    tube = "chipped:" + TEAL
    r = 0.02
    if k.far:
        for sz in (-1, 1):
            for x in (-0.66, 0.66):
                k.box((0.04, FRAME_Y - 0.1, 0.04), (x, (FRAME_Y + 0.1) / 2, sz * FRAME_Z), "paint:" + TEAL, bevel=0, keep=True)
            k.box((1.36, 0.04, 0.04), (0, FRAME_Y, sz * FRAME_Z), "paint:" + TEAL, bevel=0, keep=True)
        return
    for sz in (-1, 1):
        z = sz * FRAME_Z
        k.tube([(-0.66, 0.11, z), (-0.66, FRAME_Y, z), (0.66, FRAME_Y, z), (0.66, 0.11, z)], r, tube, seg=8, bend=0.09, keep=True)
        k.tube([(-0.66, 0.78, z), (0.02, 0.78, z)], r * 0.85, tube, seg=6, keep=1)   # the tank's side rail
        k.tube([(0.02, 0.12, z), (0.02, FRAME_Y, z)], r * 0.85, tube, seg=6, keep=1)  # and its post
        for x in (-0.66, 0.02, 0.66):
            k.box((0.075, 0.012, 0.06), (x, 0.126, z), "steel:" + STEEL_D, bevel=0, keep=False)
    for x in (-0.60, 0.60):
        k.tube([(x, FRAME_Y, -FRAME_Z), (x, FRAME_Y, FRAME_Z)], r, tube, seg=8, keep=True)
    # the lifting beam across the top with its eye, a bolted splint where one upright was bent
    k.box((0.05, 0.03, 2 * FRAME_Z), (0.10, FRAME_Y + 0.005, 0), "worn:" + STEEL_D, bevel=0, keep=1)
    k.lathe([(0.03, 0.0), (0.045, 0.0), (0.045, 0.018), (0.03, 0.018)], (0.10, FRAME_Y + 0.065, -0.009), "steel:" + STEEL_M, (90, 0, 0), seg=10, caps=False, keep=False)
    k.box((0.04, 0.18, 0.01), (0.66, 0.62, FRAME_Z + 0.022), "rusty:" + STEEL_D, bevel=0, keep=False)
    for y in (0.56, 0.68):
        _stud(k, (0.66, y, FRAME_Z + 0.03), (0, 0, 1), r=0.012)


def _controls(k: Kit) -> None:
    """The control box on the -X end: an enamel cabinet under a rain hood, one amber pilot lamp."""
    cx, cy = -0.635, 0.53
    k.box((0.15, 0.46, 0.42), (cx, cy, 0), "worn:" + CREAM, bevel=0.016, keep=True)
    if k.far:
        return
    for sz in (-1, 1):
        k.box((0.05, 0.17, 0.05), (cx + 0.02, 0.215, sz * 0.15), "steel:" + GRAPHITE, bevel=0, keep=1)
    k.box((0.21, 0.014, 0.47), (cx - 0.015, cy + 0.243, 0), "chipped:" + TEAL, (0, 0, -7), bevel=0, keep=1)
    k.push((cx - 0.075, cy, 0), (0, -90, 0))  # the door: local +Z is out (-X), local +X is the yard's +Z
    k.box((0.37, 0.41, 0.012), (0, 0, 0.004), "panel:" + CREAM_D, bevel=0.004, fit=True, keep=1)
    for sy in (-1, 1):
        k.cyl(0.011, 0.06, (-0.196, sy * 0.13, 0.008), "steel:" + STEEL_M, bevel=0, seg=6, keep=False)
    k.box((0.022, 0.07, 0.02), (0.165, -0.02, 0.018), "steel:" + STEEL_D, bevel=0.004, keep=False)
    # the gauge: a brass bezel, a cream dial, the needle
    k.cyl(0.062, 0.022, (-0.075, 0.085, 0.02), "steel:" + BRASS, (90, 0, 0), bevel=0.006, seg=14, keep=1)
    k.cyl(0.05, 0.004, (-0.075, 0.085, 0.032), "paint:" + mix(CREAM, "ffffff", 0.35), (90, 0, 0), bevel=0, seg=14, keep=1)
    k.box((0.006, 0.042, 0.003), (-0.067, 0.097, 0.036), "rubber:" + IRON, (0, 0, -34), bevel=0, keep=False)
    k.cyl(0.008, 0.006, (-0.075, 0.085, 0.036), "steel:" + STEEL_D, (90, 0, 0), bevel=0, seg=6, keep=False)
    # the pilot lamp in its bezel
    k.cyl(0.034, 0.012, (0.085, 0.105, 0.016), "steel:" + STEEL_D, (90, 0, 0), bevel=0, seg=10, keep=1)
    k.lathe([(0.024, 0.0), (0.024, 0.012), (0.016, 0.022), (0.0, 0.026)], (0.085, 0.105, 0.02), "pilot:" + AMBER, (90, 0, 0), seg=10, keep=1, size=0.2)
    # the breaker: the one orange lever in its slotted plate
    k.box((0.07, 0.12, 0.012), (0.085, -0.075, 0.014), "rubber:" + shade(IRON, 0.8), bevel=0, keep=1)
    k.box((0.026, 0.075, 0.035), (0.085, -0.055, 0.036), "paint:" + ORANGE, (-28, 0, 0), bevel=0.006, keep=1)
    # two fuses, the rating plate, a witness mark
    for i in range(2):
        k.cyl(0.014, 0.018, (-0.115 + i * 0.045, -0.045, 0.018), "rubber:" + IRON, (90, 0, 0), bevel=0, seg=6, keep=False)
    k.box((0.13, 0.05, 0.005), (-0.075, -0.125, 0.012), "steel:" + STEEL, bevel=0, keep=False)
    k.quad((0.11, 0.035), (-0.075, -0.125, 0.0155), "paint:fff3d8@label")
    k.quad((0.04, 0.04), (0.14, 0.16, 0.0115), "paint:ffffff@dot")
    k.pop()
    # the power cable out of a gland under the box and off toward the lean-to
    k.cyl(0.03, 0.035, (cx, cy - 0.245, 0.13), "steel:" + STEEL_M, bevel=0, seg=8, keep=False)
    k.tube([(cx, cy - 0.25, 0.13), (cx - 0.01, 0.13, 0.20), (-0.80, 0.028, 0.32), (-1.15, 0.028, 0.44), (-1.50, 0.028, 0.60)], 0.024, "rubber:" + RUBBER, seg=6, bend=0.10, keep=1)


def build(k: Kit) -> None:
    k.part("Generator")
    _skid(k)
    _engine(k)
    _alternator(k)
    _radiator(k)
    _tank(k)
    _exhaust(k)
    _frame(k)
    _controls(k)
