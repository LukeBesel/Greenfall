"""The Belt Drive's feed pad and turntable (automation/conveyor.gd, systems/camp/machines/conveyor_model.gd).

Parts (the belts and their legs are in conveyor_belt.py):
  Pad   origin on the ground at the hopper spot (Stations.HOPPER_POS). A 1.8 m floor plate with
        hazard borders, bale guides on the +Z and +X edges, the gantry over the +Z edge (columns at
        x = +-0.95, z = 1.0, 2.3 m: the game's two colliders), the beacon's socket on its right end,
        the two stubs the picture sign stands on, and the drive (motor, gearbox, belt guard) at +X.
  Disc  the roller turntable, origin at its pivot 0.1 m above the ground (the game's Turntable
        node). Roller tops at 0.10 m: a bale rides 0.2 m above the ground.
The main belt leaves over the -X edge, the recycler's over the -Z edge.
"""
from kit import *  # noqa: F401,F403

NAME = "conveyor"
HALF = 0.9


def build(k: Kit) -> None:
    _pad(k)
    _disc(k)


def nut(k: Kit, pos, rot=(0, 0, 0), r=0.014) -> None:
    """A plain hex head, near only (a quarter of kit.bolt's triangles). rot as for Kit.cyl."""
    k.cyl(r, r * 0.9, pos, "steel:" + STEEL_M, rot, seg=6, bevel=0, keep=False)


def _pad(k: Kit) -> None:
    k.part("Pad")
    h = HALF
    cream = "worn:" + CREAM
    frame = "paint:" + TEAL
    # Floor plate with a hazard border, anchor plates at the corners.
    k.box((h * 2, 0.10, h * 2), (0, 0.05, 0), "plate:" + STEEL_D, bevel=0.018, keep=True)
    k.hazard((h * 2 - 0.04, 0.12), (0, 0.10, h - 0.075), (-90, 0, 0), keep=1)
    k.hazard((h * 2 - 0.04, 0.12), (0, 0.10, -h + 0.075), (-90, 180, 0), keep=1)
    k.hazard((h * 2 - 0.30, 0.12), (h - 0.075, 0.10, 0), (-90, 90, 0), keep=1)
    k.hazard((h * 2 - 0.30, 0.12), (-h + 0.075, 0.10, 0), (-90, -90, 0), keep=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            if sx > 0 and sz > 0:
                continue
            k.box((0.15, 0.016, 0.15), (sx * (h - 0.085), 0.108, sz * (h - 0.085)), "steel:" + STEEL_M, bevel=0, keep=False)
            nut(k, (sx * (h - 0.085), 0.122, sz * (h - 0.085)), r=0.02)
    # Bale guides on the far sides: a kick plate under a rolled rail, gussets outside.
    k.box((h * 2 - 0.02, 0.21, 0.035), (0, 0.205, h - 0.045), cream, bevel=0.008, keep=True)
    k.box((0.035, 0.21, h * 2 - 0.10), (h - 0.045, 0.205, -0.04), cream, bevel=0.008, keep=True)
    k.box((h * 2 + 0.02, 0.05, 0.075), (0, 0.325, h - 0.045), frame, bevel=0.016, keep=1)
    k.box((0.075, 0.05, h * 2 - 0.06), (h - 0.045, 0.325, -0.04), frame, bevel=0.016, keep=1)
    k.box((0.11, 0.27, 0.11), (h - 0.045, 0.225, h - 0.045), "paint:" + ORANGE, bevel=0.02, keep=1)
    for x in (-0.55, 0.0, 0.55):  # stiffening ribs outside the long guide
        k.box((0.035, 0.20, 0.02), (x, 0.205, h - 0.02), "paint:" + shade(CREAM_D, 0.86), bevel=0, faces="xXYZ", keep=False)
    k.quad((0.26, 0.05), (-0.45, 0.21, h - 0.0635), "paint:ffffff@marks", (0, 180, 0))
    # Gantry over the +Z edge: columns on bolted shoes, knee braces, a beam with a lamp strip.
    for sx in (-1, 1):
        x = sx * (h + 0.05)
        z = h + 0.1
        k.box((0.32, 0.035, 0.32), (x, 0.0175, z), "steel:" + STEEL_D, bevel=0.008, keep=1)
        for bx in (-1, 1):
            for bz in (-1, 1):
                nut(k, (x + bx * 0.12, 0.041, z + bz * 0.12))
        k.box((0.17, 0.20, 0.17), (x, 0.135, z), "paint:" + TEAL_D, bevel=0.03, keep=True)
        k.cyl(0.05, 2.02, (x, 1.22, z), "worn:" + CREAM, seg=12, bevel=0, keep=True)
        for y in (0.275, 2.19):
            k.cyl(0.066, 0.09, (x, y, z), "paint:" + ORANGE, seg=10, bevel=0, keep=1)
        k.cyl(0.058, 0.035, (x, 0.62, z), "steel:" + STEEL_D, seg=10, bevel=0, keep=False)
        k.box((0.045, 0.50, 0.045), (x - sx * 0.19, 2.06, z), "paint:" + TEAL, (0, 0, sx * -45.0), bevel=0, keep=1)
        k.box((0.09, 0.012, 0.07), (x - sx * 0.375, 2.224, z), "steel:" + STEEL_D, bevel=0)
    z = h + 0.1
    k.box((h * 2 + 0.34, 0.14, 0.14), (0, 2.30, z), "paint:" + CREAM, bevel=0.025, keep=True)
    for sx in (-1, 1):
        k.box((0.09, 0.156, 0.156), (sx * (h + 0.13), 2.30, z), frame, bevel=0.02, keep=1)
        k.hazard((0.20, 0.07), (sx * 0.83, 2.30, z + 0.0705), keep=False)
        k.hazard((0.20, 0.07), (sx * 0.83, 2.30, z - 0.0705), (0, 180, 0), keep=False)
    for sz in (-1, 1):
        k.box((1.30, 0.05, 0.012), (0, 2.30, z + sz * 0.071), "rubber:" + IRON, bevel=0, keep=1)
        k.lamp((1.22, 0.026, 0.008), (0, 2.30, z + sz * 0.078), "lamp:" + AMBER, keep=1)
    # A work light under the beam, looking down at the turntable.
    k.box((0.34, 0.05, 0.12), (0, 2.205, z - 0.02), "rubber:" + IRON, (12, 0, 0), bevel=0.012, keep=1)
    k.lamp((0.28, 0.008, 0.08), (0, 2.178, z - 0.026), "lamp:" + LAMP, (12, 0, 0), keep=1)
    # The picture sign's two stubs and the beacon's socket (the game hangs both).
    for x in (-0.14, 0.14):
        k.box((0.045, 0.17, 0.045), (x, 2.44, z), "steel:" + STEEL_D, bevel=0, keep=1)
    k.cyl(0.075, 0.05, (h + 0.05, 2.395, z), "rubber:" + IRON, seg=12, bevel=0.012, keep=1)
    k.cyl(0.055, 0.02, (h + 0.05, 2.425, z), "steel:" + STEEL_M, seg=10, bevel=0)
    # Control box on the left column: a stop button, a pilot light, its conduit to the ground.
    x = -(h + 0.05)
    k.box((0.22, 0.30, 0.10), (x, 1.22, z + 0.10), "paint:" + CREAM, bevel=0.018, keep=1)
    k.box((0.24, 0.035, 0.115), (x, 1.385, z + 0.10), frame, bevel=0.01)
    k.box((0.16, 0.10, 0.012), (x, 1.14, z + 0.151), "panel:" + CREAM_D, bevel=0.003, fit=True)
    k.cyl(0.032, 0.03, (x - 0.04, 1.28, z + 0.158), "paint:" + ORANGE, (90, 0, 0), seg=10, bevel=0.008)
    k.cyl(0.04, 0.012, (x - 0.04, 1.28, z + 0.152), "steel:" + STEEL_D, (90, 0, 0), seg=10, bevel=0.003)
    k.lamp((0.04, 0.04, 0.012), (x + 0.05, 1.28, z + 0.152), "pilot:ffb060", keep=1)
    k.tube([(x, 1.07, z + 0.10), (x, 0.42, z + 0.10), (x, 0.36, z + 0.07)], 0.014, "steel:" + STEEL_M, seg=6, bend=0.03, keep=False)
    # The drive beside the pad: skid, finned motor, gearbox with its coupling into the pad, belt guard.
    k.push((h + 0.34, 0, -0.45))
    k.box((0.92, 0.05, 0.62), (0.08, 0.045, 0), "steel:" + STEEL_D, bevel=0.012, keep=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl(0.05, 0.022, (0.08 + sx * 0.38, 0.011, sz * 0.24), "rubber:" + RUBBER, seg=8, bevel=0, keep=False)
    for xx in (0.05, 0.36):
        k.box((0.07, 0.07, 0.36), (xx, 0.10, 0.02), "steel:" + STEEL_M, bevel=0)
    k.cyl(0.185, 0.46, (0.21, 0.30, 0.02), "worn:" + GREEN, (0, 0, 90), seg=16, bevel=0.03, keep=True)
    for i in range(4):
        k.cyl(0.208, 0.026, (0.07 + i * 0.09, 0.30, 0.02), "paint:" + shade(GREEN, 0.82), (0, 0, 90), seg=12, bevel=0, keep=False)
    k.cyl(0.20, 0.10, (0.49, 0.30, 0.02), "paint:" + CREAM_D, (0, 0, 90), seg=16, bevel=0.022, keep=1)  # fan cowl
    k.cyl(0.15, 0.012, (0.545, 0.30, 0.02), "perf:" + STEEL_D, (0, 0, 90), seg=12, bevel=0)
    k.box((0.18, 0.09, 0.15), (0.20, 0.515, 0.02), "paint:" + CREAM, bevel=0.02, keep=1)  # terminal box
    k.lamp((0.035, 0.035, 0.012), (0.20, 0.52, 0.098), "pilot:ffb060", keep=1)
    k.box((0.27, 0.40, 0.36), (-0.255, 0.27, 0.0), "paint:" + NAVY, bevel=0.035, keep=True)  # gearbox
    k.box((0.20, 0.26, 0.012), (-0.255, 0.28, -0.184), "panel:" + shade(NAVY, 1.25), (0, 180, 0), bevel=0.003, fit=True)
    k.box((0.23, 0.03, 0.30), (-0.255, 0.478, 0.0), "steel:" + STEEL_D, bevel=0.008)
    k.cyl(0.026, 0.035, (-0.255, 0.505, -0.06), "steel:" + BRASS, seg=8, bevel=0.006)  # oil filler
    k.cyl(0.075, 0.05, (-0.365, 0.27, 0.0), "steel:" + STEEL_M, (0, 0, 90), seg=12, bevel=0.01, keep=1)  # coupling
    k.cyl(0.04, 0.12, (-0.40, 0.27, 0.0), "steel:" + STEEL, (0, 0, 90), seg=10, bevel=0)
    k.cyl(0.05, 0.08, (-0.08, 0.30, 0.02), "steel:" + STEEL_M, (0, 0, 90), seg=10, bevel=0)  # motor shaft
    # Belt guard on the outer face: a pressed cover over two pulleys, hazard on its top edge.
    k.box((0.62, 0.34, 0.075), (-0.03, 0.30, 0.225), cream, bevel=0.03, keep=True)
    k.box((0.50, 0.22, 0.012), (-0.03, 0.30, 0.266), "perf:" + CREAM_D, bevel=0.003, keep=1)
    k.cyl(0.105, 0.02, (-0.20, 0.30, 0.273), "steel:" + STEEL_D, (90, 0, 0), seg=14, bevel=0)
    k.cyl(0.07, 0.02, (0.15, 0.30, 0.273), "steel:" + STEEL_D, (90, 0, 0), seg=12, bevel=0)
    for xx in (-0.20, 0.15):
        k.cyl(0.024, 0.03, (xx, 0.30, 0.282), "steel:" + STEEL, (90, 0, 0), seg=8, bevel=0)
    for bx in (-1, 1):
        for by in (-1, 1):
            nut(k, (-0.03 + bx * 0.285, 0.30 + by * 0.145, 0.267), (90, 0, 0), r=0.011)
    k.hazard((0.56, 0.05), (-0.03, 0.4705, 0.225), (-90, 0, 0), keep=False)
    k.pop()
    # Power: from the terminal box down to the ground and round to a junction box on the right column.
    jx, jz = h + 0.05, h + 0.1
    k.box((0.13, 0.17, 0.07), (jx, 0.50, jz - 0.085), "steel:" + STEEL_D, bevel=0.012)
    run = [(h + 0.54, 0.51, -0.36), (h + 0.54, 0.51, -0.24), (h + 0.54, 0.10, -0.20), (h + 0.50, 0.024, -0.08), (h + 0.30, 0.024, 0.62),
        (jx, 0.024, jz - 0.20), (jx, 0.42, jz - 0.10)]
    if k.low:
        run = run[2:]
    k.tube(run, 0.02, "rubber:" + RUBBER, seg=5, bend=0.07, keep=1)


def _disc(k: Kit) -> None:
    k.part("Disc")
    # A teal ring round a steel deck with a bed of live rollers; two orange marks show its heading.
    k.cyl(0.76, 0.05, (0, 0.025, 0), "paint:" + TEAL, seg=24, bevel=0.012, keep=True)
    k.cyl(0.705, 0.065, (0, 0.0375, 0), "plate:" + STEEL_D, seg=24, bevel=0, keep=True)
    for i in range(7):
        z = -0.48 + i * 0.16
        half = math.sqrt(0.66 * 0.66 - z * z) - 0.035
        if k.far:
            continue
        k.cyl(0.036, half * 2, (0, 0.064, z), "steel:" + STEEL, (0, 0, 90), seg=10, bevel=0, keep=True)
        for sx in (-1, 1):
            k.box((0.03, 0.05, 0.085), (sx * (half + 0.016), 0.085, z), "steel:" + STEEL_M, bevel=0, faces="xXYzZ", keep=False)
    if k.far:
        k.box((1.0, 0.03, 1.1), (0, 0.085, 0), "steel:" + STEEL, bevel=0, keep=True)
    for sx in (-1, 1):
        k.prism([(-0.05, -0.045), (0.05, 0), (-0.05, 0.045)], 0.012, (sx * 0.705, 0.058, 0), "paint:" + ORANGE, (90, 0 if sx > 0 else 180, 0), keep=1)
    for a in range(8):
        ang = math.radians(22.5 + a * 45)
        nut(k, (math.cos(ang) * 0.733, 0.054, math.sin(ang) * 0.733), r=0.012)
