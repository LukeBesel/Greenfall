"""The Belt Drive's belts (automation/conveyor.gd): pieces the game joins into a run of any length
(systems/camp/machines/conveyor_model.gd).

A run's own space: +X along the belt, the belt's top surface at y = 0 (the game's scrolling plane,
0.78 m wide), origin at the run's middle.
  BeltRail     a MODULE m slice of the frame, centred: side plates, top rails, stringers, the bed
               and the return belt. It has nothing that varies along X, so the game stretches it
               (0.67 to 1.5 times) to fill a run with a whole number of slices.
  BeltBay      what stands once per slice and is never stretched: a rib and bolt on each side, a
               return idler and its hangers.
  BeltEnd      a run's end, origin at the end of the belt surface, +X pointing out: the drum, its
               bearing blocks and take-up screws, orange end shoes (all within 0.2 m of the end).
               Turned half round for the tail.
  BeltKnuckle  where two runs meet at an angle: a round cheek on each side and a bend roller.
  BeltFoot     a pair of feet on the ground (origin between them, the belt running along X).
  BeltPost     a pair of legs 1 m tall, stretched in Y to the height they must reach.
  BeltTie      the cross tie between a pair of legs (also the saddle under the frame).
"""
from kit import *  # noqa: F401,F403

NAME = "conveyor_belt"
MODULE = 0.5
W = 0.78          # the belt
ZS = W / 2 + 0.03  # the side plates' middle
LEG_Z = W / 2 + 0.04


def build(k: Kit) -> None:
    k.ground_ao = False  # the runs hang in the air; the feet get their own shade
    _rail(k)
    _bay(k)
    _end(k)
    _knuckle(k)
    _legs(k)


def _rail(k: Kit) -> None:
    k.part("BeltRail")
    m = MODULE
    side = "yzYZ"  # no end faces: the next slice starts there
    if k.far:
        k.box((m, 0.26, 2 * ZS + 0.06), (0, -0.08, 0), "worn:" + CREAM, bevel=0, keep=True, faces=side)
        return
    for s in (-1, 1):
        k.box((m, 0.21, 0.028), (0, -0.025, s * ZS), "worn:" + CREAM, bevel=0, keep=True, faces=side)
        k.box((m, 0.045, 0.07), (0, 0.10, s * (ZS + 0.012)), "paint:" + TEAL, bevel=0, keep=True, faces=side)
        k.box((m, 0.06, 0.075), (0, -0.16, s * (ZS + 0.012)), "paint:" + NAVY, bevel=0, keep=True, faces=side)
        if k.near:  # rubber skirt sealing the belt's edge
            k.box((m, 0.035, 0.016), (0, 0.016, s * (W / 2 + 0.006)), "rubber:" + RUBBER, bevel=0, keep=True, faces="yY" + ("z" if s > 0 else "Z"))
    k.box((m, 0.02, W + 0.03), (0, -0.016, 0), "steel:" + STEEL_D, bevel=0, keep=True, faces="yY")
    k.box((m, 0.012, W - 0.06), (0, -0.205, 0), "rubber:" + shade(RUBBER, 1.5), bevel=0, keep=True, faces="yY")


def _bay(k: Kit) -> None:
    k.part("BeltBay")
    if k.far:
        k.box((0.01, 0.01, 0.01), (0, -0.1, 0), "steel:" + STEEL_D, bevel=0, keep=True, faces="Y")  # the part must exist
        return
    for s in (-1, 1):
        k.box((0.05, 0.20, 0.022), (0, -0.025, s * (ZS + 0.024)), "paint:" + shade(CREAM_D, 0.86), bevel=0, keep=True, faces="xXyY" + ("Z" if s > 0 else "z"))
        if k.near:
            k.cyl(0.014, 0.012, (0, 0.03, s * (ZS + 0.040)), "steel:" + STEEL, (90, 0, 0), seg=6, bevel=0, keep=True)
            k.box((0.036, 0.12, 0.02), (0.11, -0.19, s * (W / 2 - 0.015)), "steel:" + STEEL_M, bevel=0, keep=True, faces="xXzZ")
    k.cyl(0.03, W - 0.05, (0.11, -0.245, 0), "steel:" + STEEL, (90, 0, 0), seg=8, bevel=0, keep=False)


def _end(k: Kit) -> None:
    k.part("BeltEnd")
    # The drum: a lagged shell between two steel ends, its top level with the belt.
    k.cyl(0.074, W - 0.02, (0, -0.076, 0), "rubber:" + shade(RUBBER, 1.7), (90, 0, 0), seg=14, bevel=0, keep=True)
    for s in (-1, 1):
        z = s * (ZS + 0.012)
        k.cyl(0.03, 0.10, (0, -0.076, s * (W / 2 + 0.03)), "steel:" + STEEL, (90, 0, 0), seg=8, bevel=0, keep=1)
        # The orange end shoe closing the frame, and a bearing block that slides on a take-up screw.
        k.box((0.20, 0.30, 0.085), (-0.085, -0.045, z), "paint:" + ORANGE, bevel=0.022, keep=True)
        k.box((0.13, 0.13, 0.05), (0.0, -0.076, s * (ZS + 0.062)), "paint:" + TEAL_D, bevel=0.02, keep=1)
        k.cyl(0.042, 0.03, (0.0, -0.076, s * (ZS + 0.092)), "steel:" + STEEL_M, (90, 0, 0), seg=10, bevel=0)
        k.cyl(0.016, 0.02, (0.0, -0.076, s * (ZS + 0.108)), "steel:" + STEEL, (90, 0, 0), seg=6, bevel=0)
        k.cyl(0.011, 0.12, (-0.11, -0.076, s * (ZS + 0.066)), "steel:" + STEEL, (0, 0, 90), seg=6, bevel=0, keep=False)
        k.box((0.028, 0.075, 0.045), (-0.175, -0.076, s * (ZS + 0.06)), "steel:" + STEEL_D, bevel=0)
        k.cyl(0.02, 0.022, (-0.198, -0.076, s * (ZS + 0.066)), "steel:" + STEEL_M, (0, 0, 90), seg=6, bevel=0)
        k.hazard((0.16, 0.05), (-0.085, 0.065, s * (ZS + 0.0555)), (0, 0 if s > 0 else 180, 0), keep=False)
    # A scraper bar under the drum and the nip guard across the top.
    k.box((0.03, 0.05, W + 0.02), (0.02, -0.175, 0), "steel:" + STEEL_D, bevel=0, keep=1)
    k.box((0.012, 0.035, W - 0.04), (0.045, -0.155, 0), "rubber:" + RUBBER, (0, 0, -25), bevel=0)


def _knuckle(k: Kit) -> None:
    k.part("BeltKnuckle")
    for s in (-1, 1):
        k.cyl(0.155, 0.05, (0, -0.03, s * (ZS + 0.018)), "paint:" + TEAL_D, (90, 0, 0), seg=12, bevel=0.012, keep=True)
        k.cyl(0.07, 0.02, (0, -0.03, s * (ZS + 0.048)), "steel:" + STEEL_M, (90, 0, 0), seg=10, bevel=0)
        k.cyl(0.022, 0.02, (0, -0.03, s * (ZS + 0.062)), "steel:" + STEEL, (90, 0, 0), seg=6, bevel=0)
    k.cyl(0.045, W + 0.02, (0, -0.062, 0), "steel:" + STEEL, (90, 0, 0), seg=10, bevel=0, keep=1)


def _legs(k: Kit) -> None:
    k.part("BeltFoot")
    for s in (-1, 1):
        z = s * LEG_Z
        if k.far:
            continue
        k.box((0.19, 0.022, 0.19), (0, 0.011, z), "steel:" + STEEL_D, bevel=0, keep=1, ao=0.8)
        k.box((0.10, 0.07, 0.10), (0, 0.055, z), "paint:" + NAVY, bevel=0.014, ao=0.85)
        for sx in (-1,):
            k.cyl(0.013, 0.012, (sx * 0.065, 0.027, z + s * 0.065), "steel:" + STEEL_M, seg=6, bevel=0, keep=False)
    if k.far:
        k.box((0.01, 0.01, 0.01), (0, 0.01, 0), "steel:" + STEEL_D, bevel=0, keep=True, faces="Y")
    k.part("BeltPost")
    for s in (-1, 1):
        k.box((0.06, 1.0, 0.06), (0, 0.5, s * LEG_Z), "paint:" + TEAL_D, bevel=0, keep=True, faces="xzXZ")
    k.part("BeltTie")
    if k.far:
        k.box((0.01, 0.01, 0.01), (0, 0, 0), "steel:" + STEEL_D, bevel=0, keep=True, faces="Y")
        return
    k.box((0.045, 0.045, 2 * LEG_Z - 0.06), (0, 0, 0), "paint:" + TEAL_D, bevel=0, keep=True, faces="xyXY")
    for s in (-1, 1):
        k.box((0.09, 0.07, 0.012), (0, 0, s * (LEG_Z + 0.036)), "paint:" + NAVY, bevel=0, keep=1)
        k.cyl(0.013, 0.012, (0, 0, s * (LEG_Z + 0.046)), "steel:" + STEEL_M, (90, 0, 0), seg=6, bevel=0, keep=False)
