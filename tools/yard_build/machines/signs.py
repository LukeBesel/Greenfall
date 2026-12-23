"""The hardware of the yard's round picture signs (systems/camp/machine_art.gd: put_sign,
sign_post, sign_stalk). The picture itself (the enamel face and its low-relief pictogram) stays
drawn by the game from data/machine_art.json; this file is what holds it.

Every ring part is modelled at the pictogram's base size (MachineArt.SIGN_BASE, 0.72 m across), its
origin at the sign's centre, facing +Z; the game scales it to each sign's size. The game's own rim
disc (0.958 of the sign's radius, 0.056 m thick whatever the size) fills the ring.

Parts:
  Rim      the cast ring round a two-sided sign: steel strap, bolts and a small hood on both faces
  RimBack  the same for a one-sided sign: a pressed back pan and a bracket stub reaching -Z
  Yoke     under a ring: the cradle and the socket a post goes into (origin: the sign's centre)
  Foot     a post's cast foot on its base plate (origin on the ground, 0.34 m high)
  Shaft    one metre of post from the origin up (the game stretches it in Y)
  Stalk    a short stalk for a bench top or a roof edge (origin: its foot, 0.3 m to the ring)
"""
import math

from kit import *  # noqa: F401,F403

NAME = "signs"

R = 0.36          # the sign's radius at its base size
R_IN = 0.338      # the ring's bore (the game's rim disc reaches 0.345)
R_OUT = 0.380
DEPTH = 0.05      # half the ring's depth
RING = "paint:" + TEAL
STRAP = "steel:" + STEEL
DARK = "steel:" + STEEL_D
SHAFT_R = 0.045
FOOT_H = 0.34


def _arc(a0: float, a1: float, r0: float, r1: float, n: int) -> list:
    """A piece of a ring in the XY plane, anticlockwise from a0 to a1 (degrees)."""
    out = [(r1 * math.cos(math.radians(a0 + (a1 - a0) * i / n)), r1 * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    inn = [(r0 * math.cos(math.radians(a1 - (a1 - a0) * i / n)), r0 * math.sin(math.radians(a1 - (a1 - a0) * i / n))) for i in range(n + 1)]
    return out + inn


def _stud(k: Kit, pos, s: int, r: float = 0.011) -> None:
    """A plain bolt head facing +Z or -Z (near only): half of kit.bolt's triangles."""
    if k.near:
        k.cyl(r, 0.01, pos, STRAP, (90 * s, 0, 0), bevel=0, seg=6, keep=True)


def _ring(k: Kit, two_sided: bool) -> None:
    if k.far:
        # A plain disc: it sits inside the game's own disc while that is drawn, and stands in for
        # the sign (ring colour, cream face) where a caller hides the picture at distance.
        k.cyl(R_OUT, 0.05, (0, 0, 0), RING, (90, 0, 0), bevel=0, seg=30, keep=True)
        k.cyl(0.315, 0.076, (0, 0, 0.0 if two_sided else 0.004), "paint:" + CREAM, (90, 0, 0), bevel=0, seg=30, keep=True)
        return
    back = -DEPTH if two_sided else -0.03
    prof = [(R_IN, back + 0.006), (R_IN + 0.016, back), (R_OUT - 0.008, back), (R_OUT, back + 0.008),
        (R_OUT, DEPTH - 0.008), (R_OUT - 0.008, DEPTH), (R_IN + 0.016, DEPTH), (R_IN, DEPTH - 0.006)]
    k.lathe(prof, (0, 0, 0), RING, (90, 0, 0), seg=32, keep=True, caps=False, crease=30.0)
    # The steel strap round the ring, drawn tight by a clamp at the bottom.
    k.lathe([(R_OUT - 0.002, -0.017), (R_OUT + 0.006, -0.014), (R_OUT + 0.006, 0.014), (R_OUT - 0.002, 0.017)], (0, 0, 0), STRAP, (90, 0, 0),
        seg=32, keep=True, caps=False, crease=30.0)
    k.box((0.07, 0.03, 0.05), (0, -R_OUT - 0.012, 0), DARK, bevel=0.006, keep=1)
    k.cyl(0.008, 0.10, (0, -R_OUT - 0.014, 0), STRAP, (0, 0, 90), bevel=0.002, seg=6, keep=False)
    # Bolts through the ring's face.
    for i in range(8):
        a = math.tau * (i + 0.5) / 8.0
        for s in ((1, -1) if two_sided else (1,)):
            _stud(k, (math.cos(a) * 0.360, math.sin(a) * 0.360, s * (DEPTH + 0.004)), s)
    # The hood: a strip of sheet over the top, a rolled lip at its edges, two lugs down to the ring.
    z0, z1 = (-0.088, 0.088) if two_sided else (-0.03, 0.088)
    n = 10 if k.near else 5
    k.prism(_arc(38, 142, R_OUT + 0.012, R_OUT + 0.024, n), z1 - z0, (0, 0, (z0 + z1) / 2), DARK, keep=True, crease=50.0)
    for z in ((z0, z1) if two_sided else (z1,)):
        k.prism(_arc(38, 142, R_OUT + 0.006, R_OUT + 0.030, n), 0.012, (0, 0, z - math.copysign(0.006, z)), STRAP, keep=1, crease=50.0)
    for a in (52, 128):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        k.box((0.03, 0.03, 0.07), (ca * (R_OUT + 0.008), sa * (R_OUT + 0.008), 0.0 if two_sided else 0.01), DARK, (0, 0, a - 90), bevel=0.005, keep=False)
    if not two_sided:
        # The pressed back pan, two ribs across it and the stub that goes to whatever carries it.
        k.lathe([(0.0, -0.062), (0.19, -0.062), (0.30, -0.046), (R_IN + 0.012, -0.03)], (0, 0, 0), "worn:" + TEAL_D, (90, 0, 0), seg=24, keep=True, caps=False, crease=50.0)
        k.box((0.10, 0.16, 0.14), (0, 0, -0.13), DARK, bevel=0.012, keep=True)
        k.box((0.14, 0.035, 0.10), (0, 0.05, -0.125), STRAP, bevel=0.006, keep=False)
        k.box((0.14, 0.035, 0.10), (0, -0.05, -0.125), STRAP, bevel=0.006, keep=False)
        for sx in (-1, 1):
            k.box((0.03, 0.42, 0.02), (sx * 0.15, 0, -0.064), "paint:" + TEAL_D, bevel=0.006, keep=False)


def _yoke(k: Kit) -> None:
    """The cradle under the ring and the socket for a post."""
    if k.far:
        k.cyl(0.075, 0.14, (0, -0.47, 0), DARK, bevel=0, seg=14, keep=True)
        return
    n = 8 if k.near else 4
    k.prism(_arc(232, 308, R_OUT + 0.002, R_OUT + 0.030, n), 0.085, (0, 0, 0), DARK, keep=True, crease=50.0)
    for a in (238, 302):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        for s in (1, -1):
            _stud(k, (ca * (R_OUT + 0.016), sa * (R_OUT + 0.016), s * 0.0465), s, 0.012)
    # The neck: a flared casting from the cradle into the socket, an orange band, a pinch bolt.
    k.lathe([(0.088, -0.54), (0.094, -0.532), (0.094, -0.50), (0.080, -0.492), (0.080, -0.44), (0.062, -0.415), (0.058, -0.385)], (0, 0, 0), DARK,
        seg=14, keep=True, crease=30.0)
    k.lathe([(0.081, -0.482), (0.084, -0.478), (0.084, -0.452), (0.081, -0.448)], (0, 0, 0), "paint:" + ORANGE, seg=14, keep=True, caps=False)
    k.cyl(0.012, 0.21, (0, -0.516, 0), STRAP, (90, 0, 0), bevel=0.003, seg=6, keep=False)
    for sx in (-1, 1):  # gussets from the neck out along the cradle
        k.prism([(sx * 0.05, -0.47), (sx * 0.20, -0.356), (sx * 0.17, -0.345), (sx * 0.05, -0.40)][::sx], 0.022, (0, 0, 0), DARK, keep=1)


def _foot(k: Kit) -> None:
    if k.far:
        k.cyl(0.13, FOOT_H, (0, FOOT_H / 2, 0), "worn:" + TEAL_D, bevel=0, seg=14, r_top=0.06, keep=True)
        return
    k.cyl(0.20, 0.03, (0, 0.015, 0), "steel:" + STEEL_M, bevel=0.006, seg=16, keep=True)
    for i in range(4):
        a = math.tau * (i + 0.5) / 4.0
        p = (math.cos(a) * 0.165, 0.03, math.sin(a) * 0.165)
        k.cyl(0.02, 0.012, (p[0], 0.036, p[2]), STRAP, bevel=0.003, seg=6, keep=False)
        k.cyl(0.009, 0.03, (p[0], 0.05, p[2]), "steel:" + STEEL_M, bevel=0, seg=6, keep=False)
    # The cast foot: a bell with a shoulder and a collar the post stands in.
    k.lathe([(0.150, 0.03), (0.150, 0.065), (0.128, 0.085), (0.098, 0.20), (0.082, 0.235), (0.082, 0.30), (0.074, 0.31), (0.070, FOOT_H), (SHAFT_R, FOOT_H)],
        (0, 0, 0), "worn:" + TEAL_D, seg=16, keep=True, crease=30.0)
    for i in range(4):  # ribs up the bell
        a = 90.0 * i
        k.push((0, 0, 0), (0, a, 0))
        k.prism([(0.12, 0.07), (0.155, 0.07), (0.155, 0.10), (0.088, 0.24), (0.075, 0.24)], 0.022, (0, 0, 0), "worn:" + TEAL_D, keep=1)
        k.pop()
    k.lathe([(0.083, 0.252), (0.087, 0.256), (0.087, 0.286), (0.083, 0.29)], (0, 0, 0), "paint:" + ORANGE, seg=16, keep=True, caps=False)
    k.cyl(0.011, 0.19, (0, 0.215, 0), STRAP, (0, 0, 90), bevel=0.003, seg=6, keep=False)


def _stalk(k: Kit) -> None:
    if k.far:
        k.box((0.06, 0.32, 0.06), (0, 0.16, 0), "paint:" + TEAL, bevel=0, keep=True)
        return
    k.box((0.36, 0.024, 0.15), (0, 0.012, 0), DARK, bevel=0.006, keep=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.bolt((sx * 0.15, 0.024, sz * 0.05), (0, 1, 0), r=0.011, mat=STRAP)
        k.prism([(sx * 0.03, 0.024), (sx * 0.15, 0.024), (sx * 0.03, 0.16)][::sx], 0.016, (0, 0, 0), "paint:" + TEAL, keep=1)
    k.cyl(0.034, 0.30, (0, 0.165, 0), "paint:" + TEAL, bevel=0, seg=12, keep=True)
    k.cyl(0.046, 0.05, (0, 0.05, 0), DARK, bevel=0.008, seg=12, keep=1)
    k.lathe([(0.036, 0.20), (0.040, 0.204), (0.040, 0.228), (0.036, 0.232)], (0, 0, 0), "paint:" + ORANGE, seg=12, keep=True, caps=False)
    # A saddle that takes the ring's underside.
    k.box((0.13, 0.03, 0.075), (0, 0.288, 0), DARK, bevel=0.008, keep=True)
    k.cyl(0.009, 0.10, (0, 0.288, 0), STRAP, (90, 0, 0), bevel=0.002, seg=6, keep=False)


def build(k: Kit) -> None:
    k.ground_ao = False  # the rings hang in the air: no dirt gradient from the ground
    k.part("Rim")
    _ring(k, True)
    k.part("RimBack")
    _ring(k, False)
    k.part("Yoke")
    _yoke(k)
    k.part("Foot")
    _foot(k)
    k.part("Shaft")
    k.cyl(SHAFT_R, 1.0, (0, 0.5, 0), "paint:" + TEAL, bevel=0, seg=12 if k.near else 8, keep=True)
    k.part("Stalk")
    _stalk(k)
